class ProfilesController < ApplicationController
  before_action :require_login

  def show
    @user = current_user
  end

  def update
    @user = current_user

    unless supported_avatar_upload?
      @user.errors.add(:base, "Фотография профиля должна быть изображением JPEG, PNG или WebP.")
      render :show, status: :unprocessable_entity
      return
    end

    if @user.update(profile_params)
      redirect_to profile_path
    else
      render :show, status: :unprocessable_entity
    end
  end

  def avatar
    current_user.avatar.purge if current_user.avatar.attached?
    redirect_to profile_path
  end

  private

  def profile_params
    params.require(:user).permit(:avatar)
  end

  def supported_avatar_upload?
    upload = params.dig(:user, :avatar)
    return true unless upload.respond_to?(:tempfile)

    tempfile = upload.tempfile
    tempfile.rewind
    detected_type = Marcel::MimeType.for(tempfile, declared_type: nil)
    User::AVATAR_CONTENT_TYPES.include?(detected_type)
  ensure
    tempfile.rewind if tempfile && !tempfile.closed?
  end
end
