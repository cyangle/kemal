# To enable the global DSL (e.g. get, post, put, etc. at top level),
# add the following line to your application code:
#
# require "kemal/global"
#
# This file includes the Kemal::DSL module into the global scope.

require "./global/config"
require "./global/route_handler"
require "./global/websocket_handler"
require "./global/filter_handler"
require "./global/init_handler"
require "./global/kemal"
require "./global/dsl"
require "./global/macros"

include Kemal::DSL
