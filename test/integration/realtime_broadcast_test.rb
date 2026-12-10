require "test_helper"
require "turbo/broadcastable/test_helper"

class RealtimeBroadcastTest < ActionDispatch::IntegrationTest
  include Turbo::Broadcastable::TestHelper

  setup do
    @user = User.create!(username: "realtime_owner", email: "realtime-owner@example.com", password: "secret123")
    post login_path, params: { email: @user.email, password: "secret123" }
    @tier_list = @user.tier_lists.create!(title: "Realtime тирлист")
    @catalog = @user.catalogs.create!(name: "Realtime каталог")
  end

  test "страница тирлиста подписывается на приватный поток владельца" do
    get tier_list_path(@tier_list)

    assert_response :success
    assert_select "turbo-cable-stream-source[signed-stream-name]", count: 2
  end

  test "создание элемента отправляет Turbo Stream broadcast с актуальной доской" do
    messages = capture_turbo_stream_broadcasts(@tier_list) do
      post tier_list_elements_path(@tier_list),
           params: { element: { title: "Broadcast элемент" } },
           headers: turbo_stream_headers
    end

    assert_response :success
    assert_equal 1, messages.size
    assert_includes messages.join, "Broadcast элемент"
  end

  test "перемещение элемента отправляет broadcast с новым рангом" do
    element = Element.create!(title: "Перемещаемый", tier_list: @tier_list)
    @tier_list.tier_list_elements.create!(element: element, rank: TierList::UNRANKED, position: 0)

    messages = capture_turbo_stream_broadcasts(@tier_list) do
      patch tier_list_layout_path(@tier_list),
            params: { layout: { "S" => [element.id], "A" => [], "B" => [], "C" => [], "D" => [], "F" => [], "unranked" => [] } },
            as: :json
    end

    assert_response :success
    assert_equal 1, messages.size
    assert_equal "S", @tier_list.tier_list_elements.find_by!(element: element).rank
    assert_includes messages.join, "Перемещаемый"
  end

  test "удаление элемента отправляет broadcast после успешной операции" do
    element = Element.create!(title: "Удаляемый", tier_list: @tier_list)
    @tier_list.tier_list_elements.create!(element: element, rank: "A", position: 0)

    messages = capture_turbo_stream_broadcasts(@tier_list) do
      delete tier_list_element_path(@tier_list, element), headers: { "ACCEPT" => "application/json" }
    end

    assert_response :success
    assert_equal 1, messages.size
    assert_not Element.exists?(element.id)
    assert_not_includes messages.join, "Удаляемый"
  end

  test "ошибка раскладки не отправляет broadcast" do
    element = Element.create!(title: "Без изменений", tier_list: @tier_list)
    placement = @tier_list.tier_list_elements.create!(element: element, rank: TierList::UNRANKED, position: 0)

    messages = capture_turbo_stream_broadcasts(@tier_list) do
      patch tier_list_layout_path(@tier_list),
            params: { layout: { "Z" => [element.id] } },
            as: :json
    end

    assert_empty messages
    assert_response :unprocessable_entity
    assert_equal TierList::UNRANKED, placement.reload.rank
  end

  test "пользователь не получает страницу потока чужого тирлиста" do
    other_user = User.create!(username: "realtime_other", email: "realtime-other@example.com", password: "secret123")
    @tier_list.update!(is_public: false)
    post logout_path
    post login_path, params: { email: other_user.email, password: "secret123" }

    get tier_list_path(@tier_list)

    assert_redirected_to tier_lists_path
  end

  test "изменение элемента каталога отправляет broadcast потока каталога" do
    element = @catalog.elements.create!(title: "Старое", rating: 5)

    messages = capture_turbo_stream_broadcasts(@catalog) do
      patch catalog_element_path(@catalog, element),
            params: { element: { title: "Новое", description: "Описание", rating: 8 } }
    end

    assert_redirected_to catalog_element_path(@catalog, element)
    assert_equal 1, messages.size
    assert_includes messages.join, "Новое"
  end

  private

  def turbo_stream_headers
    { "ACCEPT" => Mime[:turbo_stream].to_s }
  end
end
