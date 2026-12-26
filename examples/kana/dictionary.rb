# A kana-c-mini dictionary as C.
module KanaDictionary
  # The C source that holds the dictionary at +path+ as `kana_dictionary`, aligned for the reader.
  #: (String) -> String
  def self.source(path)
    blob = File.binread(path)
    words = blob.ljust((blob.bytesize + 3) / 4 * 4, "\0".b).unpack("V*")
    <<~C
      #include <stddef.h>
      #include <stdint.h>
      const uint32_t kana_dictionary[] = {
      #{words.each_slice(12).map { |row| row.join(",") }.join(",\n")}
      };
      const size_t kana_dictionary_bytes = #{blob.bytesize};
    C
  end
end
