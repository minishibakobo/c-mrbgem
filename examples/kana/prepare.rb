# Writes what this example takes from a kana-c-mini checkout: the dictionary as a C source, and a PicoRuby
# program that reads each text of tests/numbers.tsv and reports the readings that differ from the table's, where `-` means there is none.
#   ruby prepare.rb KANA_ROOT OUT_DIR
Encoding.default_external = Encoding::UTF_8
root, out = ARGV
abort "usage: ruby prepare.rb KANA_ROOT OUT_DIR" unless out
blob = File.binread(File.join(root, "dictionaries/kana-44k-tiny.krd"))
words = blob.ljust((blob.bytesize + 3) / 4 * 4, "\0".b).unpack("V*")
File.write(File.join(out, "kana_dictionary.c"), <<~C)
  #include <stddef.h>
  #include <stdint.h>
  const uint32_t kana_dictionary[] = {
  #{words.each_slice(12).map { |row| row.join(",") }.join(",\n")}
  };
  const size_t kana_dictionary_bytes = #{blob.bytesize};
C
cases = File.readlines(File.join(root, "tests/numbers.tsv"), chomp: true).reject { _1.empty? || _1.start_with?("#") }.flat_map do |line|
  text, reading, spoken = line.split("\t")
  [["Kana::NUMBERS", text, reading], ["Kana::SPOKEN | Kana::KEEP_ASCII | Kana::NUMBERS", text, spoken]].reject { [nil, "-"].include?(_1.last) }
end
File.write(File.join(out, "prog.rb"), <<~RUBY)
  puts Kana.start == Kana::OK
  bad = 0
  #{cases.map { |flags, text, want| "got = Kana.read(#{text.inspect}, #{flags}); (bad += 1; puts #{text.inspect}, got) unless got == #{want.inspect}" }.join("\n")}
  puts "#{cases.size} readings, \#{bad} wrong"
RUBY
