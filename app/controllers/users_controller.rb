class UsersController < ApplicationController
  before_action :require_login

  def show
    @user = User.find(params[:id])
    @catalogs = @user.catalogs.where(is_public: true).order(created_at: :desc)
    @tier_lists = @user.tier_lists.where(is_public: true).order(created_at: :desc)
    @relationship_state = current_user.relationship_state_with(@user)
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end
end
