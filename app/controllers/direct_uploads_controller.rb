# Authenticated replacement for ActiveStorage's engine route
# `POST /rails/active_storage/direct_uploads`.
#
# The engine's ActiveStorage::DirectUploadsController inherits from
# ActionController::Base (not ApplicationController), so none of the app's
# auth applies and any anonymous client could mint presigned PUT URLs for the
# media bucket. This subclass adds the same JWT admin check used by the API
# while keeping the engine's create/direct_upload_json behaviour untouched.
# config/routes.rb points the path here (app routes match before engine routes).
class DirectUploadsController < ActiveStorage::DirectUploadsController
  include JwtAuthentication

  before_action :authenticate_user!
end
