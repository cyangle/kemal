[![Kemal](https://avatars3.githubusercontent.com/u/15321198?v=3&s=200)](http://kemalcr.com)

# Kemal

Kemal is the Fast, Effective, Simple Web Framework for Crystal. It's perfect for building Web Applications and APIs with minimal code.

[![CI](https://github.com/kemalcr/kemal/actions/workflows/ci.yml/badge.svg)](https://github.com/kemalcr/kemal/actions/workflows/ci.yml)

## Why Kemal?

- 🚀 **Lightning Fast**: Built on Crystal, known for C-like performance
- 💡 **Super Simple**: Minimal code needed to get started
- 🛠 **Feature Rich**: Everything you need for modern web development
- 🔧 **Flexible**: Easy to extend with middleware support
- 🏗 **Scalable**: Support for multiple application instances (Multi-Tenancy) without global state.

## Quick Start

1. First, make sure you have [Crystal installed](https://crystal-lang.org/install/).

2. Add Kemal to your project's `shard.yml`:

```yaml
dependencies:
  kemal:
    github: kemalcr/kemal
```

3. Create your first Kemal app:

```crystal
require "kemal"

# Note: As of Kemal v2.0 (hypothetical), global DSL methods are opt-in.
# You can use the instance-based API:
app = Kemal::Application.new

# Basic route - responds to GET "http://localhost:3000/"
app.get "/" do
  "Hello World!"
end

# JSON API example
app.get "/api/status" do |env|
  env.response.content_type = "application/json"
  {"status": "ok"}.to_json
end

# WebSocket support
app.ws "/chat" do |socket|
  socket.send "Hello from Kemal WebSocket!"
end

app.run
```

4. Or, to enable the classic global DSL (for easy migration), require `kemal/global`:

```crystal
require "kemal"
require "kemal/global" # Enables global get, post, etc.

get "/" do
  "Hello Global World!"
end

Kemal.run
```

5. Run your application:

```bash
crystal run src/your_app.cr
```

6. Visit [http://localhost:3000](http://localhost:3000) - That's it! 🎉

## Key Features

- ✅ **Full REST Support**: Handle all HTTP verbs (GET, POST, PUT, DELETE, etc.)
- 🔌 **WebSocket Support**: Real-time bidirectional communication
- 📦 **Built-in JSON Support**: Native JSON handling
- 🗄️ **Static File Serving**: Serve your static assets easily
- 📝 **Template Support**: Built-in ECR template engine
- 🔒 **Middleware System**: Add functionality with middleware
- 🎯 **Request/Response Context**: Easy parameter and request handling
- 🍪 **Session Management**: Easy session handling with [kemal-session](https://github.com/kemalcr/kemal-session)

## Learning Resources

- 📚 [Official Documentation](http://kemalcr.com)
- 💻 [Example Applications](https://github.com/kemalcr/kemal/tree/master/examples)
- 🚀 [Getting Started Guide](http://kemalcr.com/guide/)
- 💬 [Community Chat](https://discord.gg/prSVAZJEpz)


## Contributing

We love contributions! Please read our [Contributing Guide](CONTRIBUTING.md) to get started.

## Acknowledgments

Special thanks to Manas for their work on [Frank](https://github.com/manastech/frank).

## License

Kemal is released under the MIT License.
