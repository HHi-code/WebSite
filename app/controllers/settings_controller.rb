class SettingsController < ApplicationController
  before_action :require_login

  def show
  end

  def edit_username
    @user = current_user
  end

  def update_username
    @user = current_user

    if @user.update(username_params)
      redirect_to settings_path, notice: "Никнейм успешно изменён."
    else
      render :edit_username, status: :unprocessable_entity
    end
  end

  private

  def username_params
    params.require(:user).permit(:username)
  end
end
