class NotificationsController < ApplicationController
  before_action :require_login

  def show
    @friend_requests = pending_friend_requests_for(current_user)
  end

  private

  def pending_friend_requests_for(user)
    user.received_friend_requests.pending.includes(:sender).order(created_at: :desc)
  end
end
