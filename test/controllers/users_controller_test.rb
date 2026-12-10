require "test_helper"

class UsersControllerTest < ActionDispatch::IntegrationTest
  setup do
    @owner = User.create!(username: "profile_owner", email: "profile-owner@example.com", password: "secret123")
    @visitor = User.create!(username: "profile_visitor", email: "profile-visitor@example.com", password: "secret123")
    @public_catalog = @owner.catalogs.create!(name: "Открытый каталог", description: "Описание")
    @owner.catalogs.create!(name: "Закрытый каталог", is_public: false)
    @public_tier_list = @owner.tier_lists.create!(title: "Открытый тирлист", description: "Описание тирлиста")
    @owner.tier_lists.create!(title: "Закрытый тирлист", is_public: false)
  end

  test "неавторизованный пользователь не может открыть публичный профиль" do
    get user_path(@owner)

    assert_redirected_to login_path
  end

  test "профиль показывает username и только публичный контент" do
    login_as(@visitor)

    get user_path(@owner)

    assert_response :success
    assert_select "h1.user-profile-username", text: @owner.username
    assert_select ".user-profile-page", count: 1
    assert_not_includes response.body, @owner.email
    assert_select ".public-profile-card", text: /Открытый каталог/
    assert_select ".public-profile-card", text: /Открытый тирлист/
    assert_select ".public-profile-card", text: /Закрытый каталог/, count: 0
    assert_select ".public-profile-card", text: /Закрытый тирлист/, count: 0
    assert_select ".public-profile-card a[href=?]", catalog_path(@public_catalog)
    assert_select ".public-profile-card a[href=?]", tier_list_path(@public_tier_list)
  end

  test "пустые разделы отображаются, если публичного контента нет" do
    user_without_public_content = User.create!(username: "empty_profile", email: "empty-profile@example.com", password: "secret123")
    login_as(@visitor)

    get user_path(user_without_public_content)

    assert_response :success
    assert_select ".public-profile-empty", text: /У пользователя пока нет публичных каталогов/
    assert_select ".public-profile-empty", text: /У пользователя пока нет публичных тирлистов/
  end

  test "возврат из чужого каталога ведет в профиль его владельца" do
    login_as(@visitor)

    get catalog_path(@public_catalog)

    assert_response :success
    assert_select "a.catalog-back[href=?]", user_path(@owner)
  end

  test "возврат из чужого тирлиста ведет в профиль его владельца" do
    login_as(@visitor)

    get tier_list_path(@public_tier_list)

    assert_response :success
    assert_select "a.tier-editor-back[href=?]", user_path(@owner)
  end

  test "прямая ссылка на чужой публичный объект формирует безопасный возврат" do
    login_as(@visitor)

    get catalog_path(@public_catalog, return_to: "https://example.com/unsafe")
    assert_select "a.catalog-back[href=?]", user_path(@owner)
    assert_not_includes response.body, "https://example.com/unsafe"

    get tier_list_path(@public_tier_list, return_to: "https://example.com/unsafe")
    assert_select "a.tier-editor-back[href=?]", user_path(@owner)
    assert_not_includes response.body, "https://example.com/unsafe"
  end

  test "возврат из собственных объектов сохраняет прежние маршруты" do
    post logout_path
    login_as(@owner)

    get catalog_path(@public_catalog)
    assert_select "a.catalog-back[href=?]", root_path

    get tier_list_path(@public_tier_list)
    assert_select "a.tier-editor-back[href=?]", tier_lists_path
  end

  test "профиль показывает состояние заявки и дружбы" do
    login_as(@visitor)

    get user_path(@owner)
    assert_select "#friendship-action-#{@owner.id} form input[type=submit][value='Добавить в друзья']"

    FriendRequest.create!(sender: @visitor, receiver: @owner)
    get user_path(@owner)
    assert_select "#friendship-action-#{@owner.id}", text: /Запрос отправлен/

    FriendRequest.where(sender: @visitor, receiver: @owner).update_all(status: "accepted")
    Friendship.create_between!(@visitor, @owner)
    get user_path(@owner)
    assert_select "#friendship-action-#{@owner.id}", text: /Вы друзья/
  end

  test "на собственном профиле нет кнопки добавления в друзья" do
    login_as(@owner)

    get user_path(@owner)

    assert_select ".friendship-action", count: 0
  end

  private

  def login_as(user)
    post login_path, params: { email: user.email, password: "secret123" }
  end
end
