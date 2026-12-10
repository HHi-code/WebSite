class FriendsController < ApplicationController
  before_action :require_login

  def index
    @friends = current_user.friends
  end

  def search
    username = params[:username].to_s.strip
    user = if username.present?
      User.where.not(id: current_user.id).find_by("LOWER(username) = LOWER(?)", username)
    end

    render json: {
      user: user && {
        id: user.id,
        username: user.username,
        profile_url: user_path(user),
        avatar_url: user.avatar.attached? ? url_for(user.avatar) : nil
      }
    }
  end
end
