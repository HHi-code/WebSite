class FriendshipsController < ApplicationController
  before_action :require_login

  def destroy
    friend = User.find(params[:id])
    friendship = current_user.friendships.find_by(friend_id: friend.id) ||
      current_user.reverse_friendships.find_by(user_id: friend.id)
    return head :not_found unless friendship

    friendship.destroy!
    broadcast_friendship_removal(friend)

    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.replace(
          "friends-list",
          partial: "friends/list",
          locals: { friends: current_user.friends }
        )
      end
      format.html { redirect_to friends_path }
    end
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end

  private

  def broadcast_friendship_removal(friend)
    [ [ current_user, friend ], [ friend, current_user ] ].each do |viewer, profile_user|
      viewer.broadcast_replace_to(
        [ viewer, :notifications ],
        target: "friends-list",
        partial: "friends/list",
        locals: { friends: viewer.friends }
      )
      viewer.broadcast_replace_to(
        [ viewer, :notifications ],
        target: "friendship-action-#{profile_user.id}",
        partial: "users/friendship_action",
        locals: { user: profile_user, state: viewer.relationship_state_with(profile_user) }
      )
    end
  end
end
