require "test_helper"

class TierListFlowTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "integration_owner", email: "integration-owner@example.com", password: "secret123")
  end

  test "happy path: пользователь создаёт тирлист, добавляет элемент и сохраняет его ранг" do
    get root_path
    assert_response :success

    post login_path, params: { email: @user.email, password: "secret123" }
    assert_redirected_to root_path

    get tier_lists_path
    assert_response :success

    assert_difference -> { TierList.count }, 1 do
      post tier_lists_path, params: { tier_list: { title: "Любимые фильмы", description: "Мой список" } }
    end
    assert_redirected_to tier_lists_path

    tier_list = @user.tier_lists.find_by!(title: "Любимые фильмы")
    assert_equal @user.id, tier_list.user_id

    get tier_list_path(tier_list)
    assert_response :success
    assert_select ".tier-board"

    assert_difference -> { Element.count }, 1 do
      post tier_list_elements_path(tier_list),
           params: { element: { title: "Интерстеллар" } },
           headers: turbo_stream_headers
    end
    assert_response :success

    element = tier_list.owned_elements.find_by!(title: "Интерстеллар")
    placement = tier_list.tier_list_elements.find_by!(element: element)
    assert_equal TierList::UNRANKED, placement.rank
    assert_equal 0, placement.position

    patch tier_list_layout_path(tier_list),
          params: { layout: { "S" => [element.id], "A" => [], "B" => [], "C" => [], "D" => [], "F" => [], "unranked" => [] } },
          as: :json

    assert_response :success
    placement = tier_list.tier_list_elements.find_by!(element: element)
    assert_equal "S", placement.rank
    assert_equal 0, placement.position

    get tier_list_path(tier_list)
    assert_response :success
    assert_select '.tier-rank-label[data-rank="S"] + .tier-zone .tier-card[data-element-id=?]', element.id.to_s
  end

  test "неавторизованный пользователь не может создать тирлист" do
    assert_no_difference -> { TierList.count } do
      post tier_lists_path, params: { tier_list: { title: "Чужой список" } }
    end

    assert_redirected_to login_path
  end

  test "пользователь не может изменить чужой тирлист" do
    tier_list = @user.tier_lists.create!(title: "Приватный список")
    element = Element.create!(title: "Элемент", tier_list: tier_list)
    placement = tier_list.tier_list_elements.create!(element: element, rank: TierList::UNRANKED, position: 0)

    other_user = User.create!(username: "integration_other", email: "integration-other@example.com", password: "secret123")
    post logout_path
    post login_path, params: { email: other_user.email, password: "secret123" }

    patch tier_list_layout_path(tier_list),
          params: { layout: { "S" => [element.id], "A" => [], "B" => [], "C" => [], "D" => [], "F" => [], "unranked" => [] } },
          as: :json

    assert_response :not_found
    assert_equal [TierList::UNRANKED, 0], [placement.reload.rank, placement.position]
    assert_equal tier_list.id, element.reload.tier_list_id
  end

  test "некорректный ранг не изменяет существующую раскладку" do
    post login_path, params: { email: @user.email, password: "secret123" }
    tier_list = @user.tier_lists.create!(title: "Проверка ранга")
    element = Element.create!(title: "Элемент", tier_list: tier_list)
    placement = tier_list.tier_list_elements.create!(element: element, rank: TierList::UNRANKED, position: 0)

    patch tier_list_layout_path(tier_list),
          params: { layout: { "Z" => [element.id] } },
          as: :json

    assert_response :unprocessable_entity
    assert_equal [TierList::UNRANKED, 0], [placement.reload.rank, placement.position]
    assert_equal({ "errors" => ["Некорректный ранг"] }, JSON.parse(response.body))
  end

  private

  def turbo_stream_headers
    { "ACCEPT" => Mime[:turbo_stream].to_s }
  end
end
