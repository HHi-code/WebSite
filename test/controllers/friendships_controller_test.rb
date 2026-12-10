require "test_helper"

class FriendshipsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "remove_owner", email: "remove-owner@example.com", password: "secret123")
    @friend = User.create!(username: "remove_friend", email: "remove-friend@example.com", password: "secret123")
    @other_friend = User.create!(username: "keep_friend", email: "keep-friend@example.com", password: "secret123")
    Friendship.create_between!(@user, @friend)
    Friendship.create_between!(@user, @other_friend)
    login_as(@user)
  end

  test "удаляет дружбу текущего пользователя и обновляет список" do
    delete friendship_path(@friend), headers: turbo_stream_headers

    assert_response :success
    assert_not Friendship.exists_between?(@user, @friend)
    assert Friendship.exists_between?(@user, @other_friend)
    assert User.exists?(@friend.id)
    assert_select "turbo-stream[action=replace][target=friends-list]"
  end

  test "другой участник той же дружбы также может её удалить" do
    post logout_path
    login_as(@friend)

    delete friendship_path(@user), headers: turbo_stream_headers

    assert_response :success
    assert_not Friendship.exists_between?(@user, @friend)
  end

  test "после удаления последнего друга возвращается пустое состояние" do
    Friendship.where(user_id: @user.id, friend_id: @other_friend.id).destroy_all

    delete friendship_path(@friend), headers: turbo_stream_headers

    assert_response :success
    assert_includes response.body, "У вас пока нет друзей"
  end

  test "нельзя удалить связь, в которой текущий пользователь не участвует" do
    outsider = User.create!(username: "remove_outsider", email: "remove-outsider@example.com", password: "secret123")
    post logout_path
    login_as(outsider)

    delete friendship_path(@friend)

    assert_response :not_found
    assert Friendship.exists_between?(@user, @friend)
  end

  test "карточка содержит скрытую при наведении кнопку и подтверждение" do
    get friends_path

    assert_select ".friend-delete-button[aria-label=?]", "Удалить #{@friend.username} из друзей"
    assert_select "[data-modal-target=deleteOverlay]"
    assert_select "[data-modal-target=deleteMessage]"
    assert_select "[data-action='modal#confirmDelete']", text: "Удалить"
    assert_select "[data-action='modal#closeDeleteConfirmation']", text: "Отмена"
  end

  private

  def login_as(user)
    post login_path, params: { email: user.email, password: "secret123" }
  end

  def turbo_stream_headers
    { "ACCEPT" => Mime[:turbo_stream].to_s }
  end
end
