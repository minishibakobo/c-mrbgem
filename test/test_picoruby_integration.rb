require "test_helper"
require "picoruby_build"

class TestPicorubyIntegration < Test::Unit::TestCase
  LIVE = ENV.fetch("LIVE_ROOT", "")
  CJSON = ENV.fetch("CJSON_ROOT", "")
  KANA = ENV.fetch("KANA_ROOT", "")
  KOYORI = ENV.fetch("KOYORI_ROOT", "")
  KOYORI_EXAMPLE = File.expand_path("../examples/koyori", __dir__)
  SPEECH_EXAMPLE = File.expand_path("../examples/speech", __dir__)
  KANA_EXAMPLE = File.expand_path("../examples/kana", __dir__)
  EXAMPLE = File.expand_path("../examples/live", __dir__)

  PROGRAM = <<~'RUBY'
    c = Counter.new(3)
    puts Counter.add(c, 4) == Counter::OK, Counter.add(c, 101) == Counter::FULL
    puts Counter.is_even(c), Counter.half(c), Counter.label(c, "n=", 2)
    p Counter.label(c, "", 0)
    puts Counter.label(c, "abcdef"[1, 3], 9), Counter.label(c, "no=".dup, 3)
    puts Counter.scale(1.5, true), Counter.scale(1.5, false), Counter.counter_hash(c)
    begin
      Counter.add(c, "1")
    rescue TypeError
      puts "TypeError"
    end
    Counter.free(c)
  RUBY
  EXPECTED = "true\ntrue\nfalse\n3.5\nn=7\nnil\nbcd7\nno=7\n3.0\n1.5\n7\nTypeError\n"

  ARCHIVES = File.expand_path("fixtures/archive", __dir__)

  ARCHIVE_PROGRAM = <<~'RUBY'
    p Left.total(5), Right.total(5), Left.total(-1)
    a = Left.label(3)
    b = Right.label(3)
    p a, b
  RUBY
  ARCHIVE_EXPECTED = "10\n100\n-1\n\"shelf 3\"\n\"shelf 30\"\n"

  PicoRubyBuild::VMS.each_key do |vm|
    define_method("test_c_code_runs_on_#{vm}") do
      assert_equal EXPECTED, run_with_gems(vm, %w[counter], PROGRAM)
    end

    define_method("test_two_cpp_static_libraries_of_the_same_names_run_on_#{vm}") do
      assert_equal ARCHIVE_EXPECTED, run_with_gems(vm, %w[left right], ARCHIVE_PROGRAM)
    end

    define_method("test_a_rust_static_library_runs_on_#{vm}") do
      omit("rustc is required") unless rustc?
      assert_equal "3\n8\n-1\n", run_with_gems(vm, %w[words], %(p Words.count("a b  c"), Words.checked_double(4), Words.checked_double(0x7fffffff)\n))
    end

    define_method("test_the_live_example_runs_on_#{vm}") do
      omit("LIVE_ROOT and CJSON_ROOT are required") if LIVE.empty? || CJSON.empty?
      assert_equal File.read("#{EXAMPLE}/prog.out"), run_with_gems(vm, %w[live], File.read("#{EXAMPLE}/prog.rb"))
    end

    define_method("test_the_kana_example_runs_on_#{vm}") do
      omit("KANA_ROOT is required") if KANA.empty?
      assert_equal "true\n65 readings, 0 wrong\n", run_with_gems(vm, %w[kana], File.read("#{kana_dir}/prog.rb"))
    end

    define_method("test_the_koyori_example_runs_on_#{vm}") do
      omit("KOYORI_ROOT is required") if KOYORI.empty?
      assert_equal File.read("#{KOYORI_EXAMPLE}/prog.out"), run_with_gems(vm, %w[koyori], File.read("#{KOYORI_EXAMPLE}/prog.rb"))
    end

    define_method("test_the_speech_example_runs_on_#{vm}") do
      omit("KANA_ROOT and KOYORI_ROOT are required") if KANA.empty? || KOYORI.empty?
      assert_speech run_with_gems(vm, %w[kana koyori], File.read("#{SPEECH_EXAMPLE}/prog.rb"))
    end
  end

  PicoRubyBuild::VMS.each_key do |vm|
    define_method("test_the_speech_example_is_one_line_of_a_build_config_on_#{vm}") do
      omit("PICORUBY_ROOT is required") if PicoRubyBuild::ROOT.empty?
      assert_speech run_program(vm, PicoRubyBuild.build(vm) { [SPEECH_EXAMPLE] }, %w[kana koyori], File.read("#{SPEECH_EXAMPLE}/prog.rb"))
    end
  end

  # Fails unless +out+, less its lines of samples, is what the speech example prints.
  #: (String) -> void
  def assert_speech(out) = assert_equal(File.read("#{SPEECH_EXAMPLE}/prog.out"), out.gsub(/^\h{4,}\n/, ""))

  # What +program+ prints on +vm+ with the gems +names+. One build for each +vm+ holds every gem of #gems.
  #: (Symbol, Array[String], String) -> String
  def run_with_gems(vm, names, program)
    omit("SPINEL_MRBGEM and PICORUBY_ROOT are required") if PicoRubyBuild::ROOT.empty? || !ENV["SPINEL_MRBGEM"]
    command = PicoRubyBuild.build(vm) do |dir|
      gems.map do |name, args|
        capture_output { CMrbgem::CLI.run([*args, "-o", name, "-d", dir]) }
        "#{dir}/picoruby-#{name}"
      end
    end
    run_program(vm, command, names, program)
  end

  # The command line's arguments for each gem whose library is there, by the gem's name.
  #: () -> Hash[String, Array[String]]
  def gems
    all = { "counter" => [Fixtures::COUNTER_H, "--source", "#{Fixtures::COUNTER}/counter.c", "-I", "#{Fixtures::COUNTER}/include"] }
    all["left"] = shelf("left", 1)
    all["right"] = shelf("right", 10)
    all["words"] = words if rustc?
    all["live"] = live unless LIVE.empty? || CJSON.empty?
    all["kana"] = kana unless KANA.empty?
    all["koyori"] = koyori unless KOYORI.empty?
    all
  end

  #: () -> bool
  def rustc? = system("rustc", "--version", out: File::NULL, err: File::NULL) == true

  # A static library of shelf.cpp whose public functions start with +side+.
  #: (String, Integer) -> Array[String]
  def shelf(side, step)
    archive = "#{tmp}/lib#{side}.a"
    unless File.file?(archive)
      system("c++", "-std=c++17", "-O1", "-DSIDE=#{side}", "-DSTEP=#{step}", "-c", "#{ARCHIVES}/shelf.cpp", "-o", "#{archive}.o", exception: true)
      system({ "ZERO_AR_DATE" => "1" }, "ar", "rcs", archive, "#{archive}.o", exception: true)
    end
    ["#{ARCHIVES}/#{side}.h", "--archive", archive, "--lib", RUBY_PLATFORM.include?("darwin") ? "c++" : "stdc++"]
  end

  #: () -> Array[String]
  def words
    archive = "#{tmp}/libwords.a"
    system("rustc", "--edition", "2021", "-O", "--crate-type", "staticlib", "#{ARCHIVES}/words.rs", "-o", archive, exception: true) unless File.file?(archive)
    ["#{ARCHIVES}/words.h", "--archive", archive]
  end

  #: () -> Array[String]
  def live
    ["#{LIVE}/include/live.h", "#{EXAMPLE}/live_adapter.h", "--source", "#{LIVE}/live.c", "--source", "#{EXAMPLE}/live_adapter.c",
     "--source", "#{CJSON}/cJSON.c", "-I", "#{LIVE}/include", "-I", CJSON, "-I", EXAMPLE]
  end

  #: () -> Array[String]
  def kana
    sources = [*%w[jdict kana_c kana_num].map { "#{KANA}/src/#{_1}.c" }, "#{KANA_EXAMPLE}/kana_adapter.c", "#{kana_dir}/kana_dictionary.c"]
    ["#{KANA}/include/kana_c.h", "#{KANA_EXAMPLE}/kana_adapter.h", *sources.flat_map { ["--source", _1] }, "-I", "#{KANA}/include", "-I", KANA_EXAMPLE]
  end

  #: () -> Array[String]
  def koyori
    sources = ["#{KOYORI_EXAMPLE}/koyori_adapter.cpp", *%w[koyori KoyoriVoice frontend/reading].map { "#{KOYORI}/src/#{_1}.cpp" }]
    ["#{KOYORI_EXAMPLE}/koyori_adapter.h", *sources.flat_map { ["--source", _1] }, "-I", "#{KOYORI}/src", "-I", KOYORI_EXAMPLE]
  end

  # The directory of the dictionary and the program that the kana example's prepare.rb writes.
  #: () -> String
  def kana_dir
    dir = "#{tmp}/kana"
    unless File.directory?(dir)
      Dir.mkdir(dir)
      system(RbConfig.ruby, "#{KANA_EXAMPLE}/prepare.rb", KANA, dir, exception: true)
    end
    dir
  end

  # A directory for what one test writes.
  #: () -> String
  def tmp = @tmp ||= File.realpath(Dir.mktmpdir)

  def teardown
    FileUtils.rm_rf(@tmp) if @tmp
  end

  # What +program+ prints on +command+, a PicoRuby for +vm+. On mruby/c it requires +names+ first.
  #: (Symbol, String, Array[String], String) -> String
  def run_program(vm, command, names, program)
    Dir.mktmpdir do |dir|
      path = "#{dir}/prog.rb"
      File.write(path, (vm == :mrubyc ? names.map { %(require "#{_1}"\n) }.join : "") + program)
      Open3.capture2e(command, path).first
    end
  end
end
