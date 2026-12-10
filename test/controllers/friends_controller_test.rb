require "test_helper"

class FriendsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "friends_owner", email: "friends-owner@example.com", password: "secret123")
  end

  test "неавторизованный пользователь перенаправляется со страницы друзей" do
    get friends_path

    assert_redirected_to login_path
  end

  test "авторизованный пользователь видит пустое состояние друзей" do
    login_as(@user)

    get friends_path

    assert_response :success
    assert_select "h1.page-title", text: "Друзья"
    assert_select ".friends-empty h2", text: "У вас пока нет друзей"
    assert_select ".friend-card", count: 0
  end

  test "поисковая строка является визуальной заглушкой" do
    login_as(@user)

    get friends_path

    assert_select ".friends-search-wrap input[name='friend_search'][placeholder='Поиск друзей...']"
    assert_select ".friends-search-wrap form", count: 0
  end

  test "боковая кнопка друзей ведёт на страницу друзей" do
    login_as(@user)

    get root_path

    assert_select ".sidebar-link[href=?]", friends_path, text: /Друзья/
  end

  test "на странице отображаются только установленные друзья" do
    friend = User.create!(username: "real_friend", email: "real-friend@example.com", password: "secret123")
    Friendship.create_between!(@user, friend)
    assert_equal [ friend.id ], @user.reload.friends.pluck(:id)
    login_as(@user)

    get friends_path

    assert_select ".friend-card-link[href=?]", user_path(friend), text: /#{friend.username}/
    assert_select ".friends-empty", count: 0
  end

  private

  def login_as(user)
    post login_path, params: { email: user.email, password: "secret123" }
  end
end
