# Kemal DSL is defined here and it's baked into global scope.
#
# The DSL currently consists of:
#
# - get post put patch delete options
# - WebSocket(ws)
# - before_*
# - error
module Kemal
  module DSL
    HTTP_METHODS   = %w[get post put patch delete options]
    FILTER_METHODS = %w[get post put patch delete options all]

    {% for method in HTTP_METHODS %}
      def {{ method.id }}(path : String, &block : HTTP::Server::Context -> _)
        Kemal.application.{{ method.id }}(path, &block)
      end
    {% end %}

    def ws(path : String, &block : HTTP::WebSocket, HTTP::Server::Context ->)
      Kemal.application.ws(path, &block)
    end

    # Defines an error handler to be called when route returns the given HTTP status code
    def error(status_code : Int32, &block : HTTP::Server::Context, Exception -> _)
      Kemal.application.error(status_code, &block)
    end

    # Defines an error handler to be called when the given exception is raised
    def error(exception : Exception.class, &block : HTTP::Server::Context, Exception -> _)
      Kemal.application.error(exception, &block)
    end

    # All the helper methods available are:
    #  - before_all, before_get, before_post, before_put, before_patch, before_delete, before_options
    #  - after_all, after_get, after_post, after_put, after_patch, after_delete, after_options
    {% for type in ["before", "after"] %}
      {% for method in FILTER_METHODS %}
        def {{ type.id }}_{{ method.id }}(path : String = "*", &block : HTTP::Server::Context -> _)
          Kemal.application.{{ type.id }}_{{ method.id }}(path, &block)
        end

        def {{ type.id }}_{{ method.id }}(paths : Array(String), &block : HTTP::Server::Context -> _)
          Kemal.application.{{ type.id }}_{{ method.id }}(paths, &block)
        end
      {% end %}
    {% end %}

    # Mounts a router at the given path prefix.
    # All routes defined in the router will be prefixed with the given path.
    #
    # ```
    # api = Kemal::Router.new
    # api.get "/users" do |env|
    #   "users"
    # end
    #
    # mount "/api/v1", api
    # # Result: GET /api/v1/users
    # ```
    def mount(path : String, router : Kemal::Router)
      Kemal.application.mount(path, router)
    end

    # Mounts a router without additional prefix.
    #
    # ```
    # api = Kemal::Router.new
    # api.get "/users" do |env|
    #   "users"
    # end
    #
    # mount api
    # # Result: GET /users
    # ```
    def mount(router : Kemal::Router)
      Kemal.application.mount(router)
    end
  end
end
