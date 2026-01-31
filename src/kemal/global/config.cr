module Kemal
  class Config
    INSTANCE = Config.new
  end

  def self.config(&)
    yield Config::INSTANCE
  end

  def self.config
    Config::INSTANCE
  end
end
