require "test_helper"

class FriendsSearchTest < ActionDispatch::IntegrationTest
  setup do
    @current_user = User.create!(username: "search_owner", email: "search-owner@example.com", password: "secret123")
    @match = User.create!(username: "Player123", email: "search-match@example.com", password: "secret123")
    login_as(@current_user)
  end

  test "точное совпадение username без учета регистра возвращает пользователя" do
    get search_friends_path, params: { username: "player123" }, as: :json

    assert_response :success
    payload = response.parsed_body
    assert_equal @match.id, payload.dig("user", "id")
    assert_equal "Player123", payload.dig("user", "username")
    assert_equal user_path(@match), payload.dig("user", "profile_url")
    assert_not_includes response.body, @match.email
  end

  test "частичное совпадение не возвращает пользователя" do
    get search_friends_path, params: { username: "Player" }, as: :json

    assert_nil response.parsed_body["user"]
  end

  test "несуществующий username не возвращает случайного пользователя" do
    get search_friends_path, params: { username: "Unknown999" }, as: :json

    assert_nil response.parsed_body["user"]
  end

  test "собственный username не возвращается в результатах" do
    get search_friends_path, params: { username: @current_user.username }, as: :json

    assert_nil response.parsed_body["user"]
  end

  test "поиск не выполняется по email" do
    get search_friends_path, params: { username: @match.email }, as: :json

    assert_nil response.parsed_body["user"]
  end

  private

  def login_as(user)
    post login_path, params: { email: user.email, password: "secret123" }
  end
end
