require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "sidebar_user", email: "sidebar@example.com", password: "secret123")
    post login_path, params: { email: @user.email, password: "secret123" }
  end

  test "настройки и уведомления ведут в свои разделы" do
    get root_path

    assert_select ".sidebar-link[href=?]", settings_path, text: /Настройки/
    assert_select ".sidebar-link[href=?]", notifications_path, text: /Уведомления/
  end
end
