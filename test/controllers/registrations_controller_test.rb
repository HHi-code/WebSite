require "test_helper"

class RegistrationsControllerTest < ActionDispatch::IntegrationTest
  test "гостевая форма на главной содержит поле никнейма" do
    get root_path

    assert_response :success
    assert_select "form[action=?] input[name='user[username]'][required]", signup_path
  end

  test "регистрация сохраняет никнейм и вход остается по email" do
    post signup_path, params: { user: { username: "new_player", email: "new-player@example.com", password: "secret123" } }

    assert_redirected_to root_path
    user = User.find_by(email: "new-player@example.com")
    assert_equal "new_player", user.username

    delete logout_path
    post login_path, params: { email: "new-player@example.com", password: "secret123" }
    assert_redirected_to root_path
  end

  test "регистрация без никнейма отклоняется" do
    post signup_path, params: { user: { email: "missing-name@example.com", password: "secret123" } }

    assert_response :unprocessable_entity
    assert_match "Никнейм", response.body
  end
end
