# Turns the output of prog.rb into 1.wav, 2.wav, ... in OUT_DIR, 24 kHz and 16 bits, and prints the rest.
#   picoruby prog.rb | ruby wav.rb OUT_DIR
Encoding.default_external = Encoding::UTF_8
out = ARGV.shift or abort "usage: ruby wav.rb OUT_DIR"
count = 0
while (line = $stdin.gets)
  puts line
  size = line[/\Aspeech (\d+)/, 1]&.to_i or next
  hex = +""
  hex << $stdin.gets.chomp while hex.size < size * 4
  pcm = [hex].pack("H*").unpack("n*").pack("v*")
  header = ["RIFF", pcm.bytesize + 36, "WAVEfmt ", 16, 1, 1, 24_000, 48_000, 2, 16, "data", pcm.bytesize].pack("a4Va8VvvVVvva4V")
  File.binwrite(File.join(out, "#{count += 1}.wav"), header + pcm)
end
