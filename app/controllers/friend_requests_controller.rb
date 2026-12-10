class FriendRequestsController < ApplicationController
  before_action :require_login

  def create
    receiver = User.find(params[:receiver_id])
    friend_request = create_request_for(receiver)

    broadcast_relationship_updates(current_user, receiver)
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "friendship-action-#{receiver.id}",
          partial: "users/friendship_action",
          locals: { user: receiver, state: current_user.relationship_state_with(receiver) }
        )
      end
      format.html { redirect_to user_path(receiver) }
    end
  rescue ActiveRecord::RecordNotFound
    head :not_found
  rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique, ArgumentError
    render_request_error(receiver)
  end

  def accept
    friend_request = current_user.received_friend_requests.find(params[:id])
    sender = friend_request.sender
    FriendRequest.transaction do
      friend_request.lock!
      return render_invalid_request unless friend_request.pending?

      friend_request.update!(status: "accepted")
      Friendship.create_between!(sender, current_user)
    end

    broadcast_relationship_updates(sender, current_user)
    render_notifications_update
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end

  def decline
    friend_request = current_user.received_friend_requests.find(params[:id])
    sender = friend_request.sender
    FriendRequest.transaction do
      friend_request.lock!
      return render_invalid_request unless friend_request.pending?

      friend_request.update!(status: "declined")
    end

    broadcast_relationship_updates(sender, current_user)
    render_notifications_update
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end

  private

  def create_request_for(receiver)
    raise ArgumentError, "Нельзя отправить заявку самому себе" if receiver.id == current_user.id
    raise ArgumentError, "Пользователи уже являются друзьями" if Friendship.exists_between?(current_user, receiver)
    raise ArgumentError, "Заявка уже ожидает ответа" if pending_request_between?(current_user, receiver)

    friend_request = current_user.sent_friend_requests.find_or_initialize_by(receiver: receiver)
    friend_request.status = "pending"
    friend_request.save!
    friend_request
  end

  def pending_request_between?(first_user, second_user)
    FriendRequest.pending.exists?(sender_id: first_user.id, receiver_id: second_user.id) ||
      FriendRequest.pending.exists?(sender_id: second_user.id, receiver_id: first_user.id)
  end

  def render_request_error(receiver)
    return head :not_found unless receiver

    render turbo_stream: turbo_stream.replace(
      "friendship-action-#{receiver.id}",
      partial: "users/friendship_action",
      locals: { user: receiver, state: current_user.relationship_state_with(receiver) }
    ), status: :unprocessable_entity
  end

  def render_invalid_request
    render json: { error: "Заявка уже обработана" }, status: :unprocessable_entity
  end

  def render_notifications_update
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: notifications_streams_for(current_user)
      end
      format.html { redirect_to notifications_path }
    end
  end

  def notifications_streams_for(user)
    [
      turbo_stream.replace(
        "friend-requests-list",
        partial: "notifications/list",
        locals: { friend_requests: user.received_friend_requests.pending.includes(:sender).order(created_at: :desc) }
      ),
      turbo_stream.replace(
        "notifications-badge",
        partial: "shared/notifications_badge",
        locals: { user: user }
      )
    ]
  end

  def broadcast_relationship_updates(first_user, second_user)
    broadcast_user_notifications(first_user)
    broadcast_user_notifications(second_user)
    broadcast_profile_action(first_user, second_user)
    broadcast_profile_action(second_user, first_user)

    return unless Friendship.exists_between?(first_user, second_user)

    [ first_user, second_user ].each do |user|
      user.broadcast_replace_to(
        [ user, :notifications ],
        target: "friends-list",
        partial: "friends/list",
        locals: { friends: user.friends }
      )
    end
  end

  def broadcast_user_notifications(user)
    user.broadcast_replace_to(
      [ user, :notifications ],
      target: "notifications-badge",
      partial: "shared/notifications_badge",
      locals: { user: user }
    )
    user.broadcast_replace_to(
      [ user, :notifications ],
      target: "friend-requests-list",
      partial: "notifications/list",
      locals: { friend_requests: user.received_friend_requests.pending.includes(:sender).order(created_at: :desc) }
    )
  end

  def broadcast_profile_action(viewer, profile_user)
    viewer.broadcast_replace_to(
      [ viewer, :notifications ],
      target: "friendship-action-#{profile_user.id}",
      partial: "users/friendship_action",
      locals: { user: profile_user, state: viewer.relationship_state_with(profile_user) }
    )
  end
end
