require "json"
require "open3"

module CMrbgem
  # A C value that crosses to Ruby: its kind (:int, :bool, :float, :str, :handle or :void) and its
  # spinel FFI spec.
  Type = Data.define(:kind, :spec)

  # A parameter: its C name, or nil, and its Type.
  Param = Data.define(:name, :type)

  # A C function that crosses to Ruby.
  Function = Data.define(:name, :ret, :params)

  # A C function that does not, and why.
  Skipped = Data.define(:name, :reason)

  # The functions and enum constants that C headers declare, read from clang's syntax tree.
  class Header
    KNOWN = {
      "_Bool" => Type.new(:bool, :bool), "bool" => Type.new(:bool, :bool), "void" => Type.new(:void, :void),
      "signed char" => Type.new(:int, :int8), "unsigned char" => Type.new(:int, :uint8),
      "short" => Type.new(:int, :int16), "unsigned short" => Type.new(:int, :uint16),
      "int" => Type.new(:int, :int), "unsigned int" => Type.new(:int, :uint32),
      "long" => Type.new(:int, :long), "unsigned long" => Type.new(:int, :size_t),
      "int8_t" => Type.new(:int, :int8), "uint8_t" => Type.new(:int, :uint8),
      "int16_t" => Type.new(:int, :int16), "uint16_t" => Type.new(:int, :uint16),
      "int32_t" => Type.new(:int, :int32), "uint32_t" => Type.new(:int, :uint32),
      "size_t" => Type.new(:int, :size_t), "intptr_t" => Type.new(:int, :long),
      "float" => Type.new(:float, :float), "double" => Type.new(:float, :double)
    }.freeze

    WIDE = ["int64_t", "uint64_t", "long long", "unsigned long long"].freeze

    HANDLE = Type.new(:handle, :long)
    STRING = Type.new(:str, :str)

    # The Function of each function that crosses, the Skipped of each that does not, and the value of
    # each enum constant by name.
    attr_reader :functions, :skipped, :constants

    # Reads +paths+ with clang, given its `-I` directories +includes+ and `-D` macros +defines+.
    #: (Array[String], ?includes: Array[String], ?defines: Array[String]) -> void
    def initialize(paths, includes: [], defines: [])
      @paths = paths.map { File.realpath(_1) }
      @functions = []
      @skipped = []
      @constants = {}
      @typedefs = {}
      @records = {}
      declarations(tree(includes, defines)).each { |node, own| read(node, own) }
      resolve
    end

    private

    #: (Array[String], Array[String]) -> Hash[String, untyped]
    def tree(includes, defines)
      flags = [*includes.map { "-I#{_1}" }, *defines.map { "-D#{_1}" }]
      source = @paths.map { %(#include "#{_1}"\n) }.join
      out, err, status = Open3.capture3("clang", "-x", "c", "-fsyntax-only", *flags, "-Xclang", "-ast-dump=json", "-", stdin_data: source)
      raise Error, "clang cannot read #{@paths.join(', ')}:\n#{err}" unless status.success?
      JSON.parse(out, max_nesting: false)
    rescue Errno::ENOENT
      raise Error, "clang is required to read the headers"
    end

    # Each top-level declaration of +tree+ with whether one of the headers itself holds it. clang writes
    # a location's file only when it differs from that of the location written before.
    #: (Hash[String, untyped]) -> Array[[Hash[String, untyped], bool]]
    def declarations(tree)
      file = nil
      visit = lambda do |value|
        case value
        when Array then value.each(&visit)
        when Hash
          file = value["file"] if value["file"]
          value.each { |key, child| visit.(child) unless key == "includedFrom" }
        end
      end
      tree.fetch("inner").map do |node|
        visit.(node["loc"])
        own = !file.nil? && File.exist?(file) && @paths.include?(File.realpath(file))
        visit.(node.except("loc"))
        [node, own]
      end
    end

    #: (Hash[String, untyped], bool) -> void
    def read(node, own)
      case node["kind"]
      when "TypedefDecl" then @typedefs[node["name"]] = node["type"]["qualType"]
      when "RecordDecl" then @records[node["name"]] ||= node["completeDefinition"] || false if node["name"]
      when "EnumDecl" then constants_of(node) if own
      when "FunctionDecl" then (@nodes ||= {})[node["name"]] = node if own
      end
    end

    #: (Hash[String, untyped]) -> void
    def constants_of(node)
      value = -1
      Array(node["inner"]).each do |child|
        next unless child["kind"] == "EnumConstantDecl"
        given = Array(child["inner"]).find { _1["kind"].end_with?("Expr") }
        value = given ? constant(given) : value + 1
        @constants[child["name"]] = value
      end
    end

    # The value clang gives the expression +node+, on the node itself or below a conversion.
    #: (Hash[String, untyped]) -> Integer
    def constant(node)
      return Integer(node["value"]) if node["kind"] == "ConstantExpr"
      inner = Array(node["inner"]).first or raise Error, "clang gives an enum constant no value"
      constant(inner)
    end

    #: () -> void
    def resolve
      (@nodes || {}).each_value do |node|
        @functions << function(node)
      rescue Error => e
        @skipped << Skipped.new(name: node["name"], reason: e.message)
      end
    end

    #: (Hash[String, untyped]) -> Function
    def function(node)
      raise Error, "it is static or inline, so it has no symbol to call" if node["storageClass"] == "static" || node["inline"]
      raise Error, "it takes variable arguments" if node["variadic"]
      params = Array(node["inner"]).select { _1["kind"] == "ParmVarDecl" }.map do |param|
        Param.new(name: param["name"], type: type(param["type"]["qualType"]))
      end
      Function.new(name: node["name"], ret: type(node["type"]["qualType"][/\A[^(]*/].strip, ret: true), params:)
    end

    # The Type of the C type +spelled+.
    #: (String, ?ret: bool) -> Type
    def type(spelled, ret: false)
      name = plain(spelled)
      return KNOWN[name] if KNOWN.key?(name)
      raise Error, "#{spelled} is 64 bits wide on every target" if WIDE.include?(name)
      return KNOWN["int"] if name.start_with?("enum ")
      return pointer(spelled, name.delete_suffix("*").strip) if name.end_with?("*")
      return type(@typedefs[name], ret:) if @typedefs.key?(name) && @typedefs[name] != name
      raise Error, "#{spelled} is passed by value or is not a type that crosses"
    end

    # +spelled+ without the qualifiers of the value itself.
    #: (String) -> String
    def plain(spelled)
      return spelled.sub(/\*\s*(?:(?:const|volatile|restrict)\s*)+\z/, "*").strip if spelled.include?("*")
      spelled.gsub(/\b(?:const|volatile)\b/, "").squeeze(" ").strip
    end

    # The Type of a pointer to +target+: a string for `const char`, a handle for a struct the headers
    # leave incomplete.
    #: (String, String) -> Type
    def pointer(spelled, target)
      raise Error, "#{spelled} is a pointer to a pointer or to a function" if target.match?(/[*(]/)
      base = plain(target)
      base = plain(@typedefs[base]) while @typedefs.key?(base) && @typedefs[base] != base && !KNOWN.key?(base)
      return STRING if base == "char" && target.match?(/\bconst\b/)
      return HANDLE if @records[base[/\Astruct (\w+)\z/, 1]] == false
      raise Error, "#{spelled} points to memory whose size and direction the header does not state"
    end
  end
end
