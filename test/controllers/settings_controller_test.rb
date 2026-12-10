require "test_helper"

class SettingsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "settings_user", email: "settings@example.com", password: "secret123")
    @other_user = User.create!(username: "other_settings", email: "other-settings@example.com", password: "secret123")
  end

  test "неавторизованный пользователь не может открыть настройки" do
    get settings_path

    assert_redirected_to login_path
  end

  test "авторизованный пользователь меняет свой никнейм" do
    post login_path, params: { email: @user.email, password: "secret123" }

    patch update_username_settings_path, params: { user: { username: "New_Name" } }

    assert_redirected_to settings_path
    assert_equal "New_Name", @user.reload.username
  end

  test "занятый никнейм отклоняется" do
    post login_path, params: { email: @user.email, password: "secret123" }

    patch update_username_settings_path, params: { user: { username: @other_user.username.upcase } }

    assert_response :unprocessable_entity
    assert_equal "settings_user", @user.reload.username
  end

  test "параметры другого пользователя не меняют его никнейм" do
    post login_path, params: { email: @user.email, password: "secret123" }

    patch "/settings/#{@other_user.id}", params: { user: { username: "hacked_name", id: @other_user.id } }

    assert_response :not_found
    assert_equal "other_settings", @other_user.reload.username
  end
end
