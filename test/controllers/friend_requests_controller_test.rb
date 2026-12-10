require "test_helper"

class FriendRequestsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @sender = User.create!(username: "request_sender", email: "request-sender@example.com", password: "secret123")
    @receiver = User.create!(username: "request_receiver", email: "request-receiver@example.com", password: "secret123")
    @other_user = User.create!(username: "request_other", email: "request-other@example.com", password: "secret123")
  end

  test "неавторизованный пользователь не может отправить заявку" do
    post friend_requests_path, params: { receiver_id: @receiver.id }

    assert_redirected_to login_path
    assert_empty FriendRequest.all
  end

  test "пользователь отправляет заявку, а повторная заявка отклоняется" do
    login_as(@sender)

    post friend_requests_path, params: { receiver_id: @receiver.id }, headers: turbo_stream_headers

    assert_response :success
    friend_request = FriendRequest.find_by!(sender: @sender, receiver: @receiver)
    assert friend_request.pending?
    assert_select "turbo-stream[action=replace][target=friendship-action-#{@receiver.id}]"

    post friend_requests_path, params: { receiver_id: @receiver.id }, headers: turbo_stream_headers

    assert_response :unprocessable_entity
    assert_equal 1, FriendRequest.where(sender: @sender, receiver: @receiver).count
  end

  test "нельзя отправить заявку самому себе" do
    login_as(@sender)

    post friend_requests_path, params: { receiver_id: @sender.id }, headers: turbo_stream_headers

    assert_response :unprocessable_entity
    assert_empty FriendRequest.all
  end

  test "получатель видит входящую заявку без email и может принять её" do
    friend_request = FriendRequest.create!(sender: @sender, receiver: @receiver)
    login_as(@receiver)

    get notifications_path

    assert_response :success
    assert_select "#friend-request-#{friend_request.id}", text: /#{@sender.username}/
    assert_not_includes response.body, @sender.email
    assert_select "a[href=?]", user_path(@sender)

    patch accept_friend_request_path(friend_request), headers: turbo_stream_headers

    assert_response :success
    assert_equal "accepted", friend_request.reload.status
    assert Friendship.exists_between?(@sender, @receiver)
    assert_includes @sender.reload.friends, @receiver
    assert_includes @receiver.reload.friends, @sender
    assert_select "turbo-stream[action=replace][target=friend-requests-list]"
  end

  test "получатель может отклонить заявку, после чего её можно отправить снова" do
    friend_request = FriendRequest.create!(sender: @sender, receiver: @receiver)
    login_as(@receiver)

    patch decline_friend_request_path(friend_request), headers: turbo_stream_headers

    assert_response :success
    assert_equal "declined", friend_request.reload.status
    assert_not Friendship.exists_between?(@sender, @receiver)

    login_as(@sender)
    post friend_requests_path, params: { receiver_id: @receiver.id }, headers: turbo_stream_headers

    assert_response :success
    assert friend_request.reload.pending?
  end

  test "нельзя принять или отклонить чужую заявку" do
    friend_request = FriendRequest.create!(sender: @sender, receiver: @receiver)
    login_as(@other_user)

    patch accept_friend_request_path(friend_request)
    assert_response :not_found
    patch decline_friend_request_path(friend_request)
    assert_response :not_found
    assert friend_request.reload.pending?
  end

  test "нельзя отправить заявку уже существующему другу" do
    Friendship.create_between!(@sender, @receiver)
    login_as(@sender)

    post friend_requests_path, params: { receiver_id: @receiver.id }, headers: turbo_stream_headers

    assert_response :unprocessable_entity
    assert_empty FriendRequest.all
  end

  test "после удаления дружбы принятую заявку можно отправить повторно" do
    friend_request = FriendRequest.create!(sender: @sender, receiver: @receiver)
    login_as(@receiver)
    patch accept_friend_request_path(friend_request), headers: turbo_stream_headers
    assert Friendship.exists_between?(@sender, @receiver)

    post logout_path
    login_as(@sender)
    delete friendship_path(@receiver), headers: turbo_stream_headers
    assert_not Friendship.exists_between?(@sender, @receiver)

    post friend_requests_path, params: { receiver_id: @receiver.id }, headers: turbo_stream_headers

    assert_response :success
    assert friend_request.reload.pending?
  end

  private

  def login_as(user)
    post login_path, params: { email: user.email, password: "secret123" }
  end

  def turbo_stream_headers
    { "ACCEPT" => Mime[:turbo_stream].to_s }
  end
end
