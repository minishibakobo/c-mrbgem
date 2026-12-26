FLAGS = Kana::SPOKEN | Kana::KEEP_ASCII | Kana::NUMBERS

def say(text)
  kana = Kana.read(text, FLAGS)
  unless Kana.status == Kana::OK
    puts "unread #{kana}"
    return
  end
  Koyori.clear
  size = 0
  until kana.empty?
    limit = 120
    n = Kana.chunk(kana, limit)
    until Koyori.prepare(kana.byteslice(0, n)) || limit <= 45
      limit -= 15
      n = Kana.chunk(kana, limit)
    end
    size = Koyori.play
    if size < 0
      puts "failed #{Koyori.error}"
      return
    end
    kana = kana.byteslice(n, kana.bytesize - n)
  end
  puts "speech #{size} #{text}"
  at = 0
  while at < size
    puts Koyori.pcm(at)
    at += 64
  end
end

puts Kana.start == Kana::OK
say "12月24日、午後7時30分に東京駅で待ち合わせです。"
say "今日は良い天気です。"
say "温度上昇を検知しました。"
say "ピコルビーが日本語を話しました。"
