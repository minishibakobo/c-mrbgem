$LOAD_PATH.unshift(File.expand_path("lib", __dir__))
require "c_mrbgem"

begin
  exit CMrbgem::CLI.run(ARGV)
rescue CMrbgem::Error => e
  warn e.message
  exit 1
end
