require "test_helper"

class TierListLayoutsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "layout_owner", email: "layout-owner@example.com", password: "secret123")
    post login_path, params: { email: @user.email, password: "secret123" }
    @tier_list = @user.tier_lists.create!(title: "Раскладка")
  end

  test "сохраняет перенос элемента из Unranked в ранг" do
    element = Element.create!(title: "Перемещаемый", tier_list: @tier_list)
    @tier_list.tier_list_elements.create!(element: element, rank: TierList::UNRANKED, position: 0)

    patch_layout("S" => [element.id], TierList::UNRANKED => [])

    assert_response :success, response.body
    placement = @tier_list.tier_list_elements.find_by!(element_id: element.id)
    assert_equal ["S", 0], [placement.rank, placement.position]
  end

  test "пересчитывает позиции в порядке, переданном drag-and-drop" do
    first = create_ranked_element("Первый", "A", 0)
    second = create_ranked_element("Второй", "A", 1)

    patch_layout("A" => [second.element_id, first.element_id])

    assert_response :success, response.body
    assert_equal [[second.element_id, 0], [first.element_id, 1]],
                 @tier_list.tier_list_elements.where(rank: "A").order(:position).pluck(:element_id, :position)
  end

  test "владелец перемещает элемент между рангами и обратно в unranked" do
    placement = create_ranked_element("Перемещаемый между рангами", "S", 0)
    element_id = placement.element_id

    patch_layout("A" => [element_id], TierList::UNRANKED => [])
    assert_response :success
    assert_equal "A", @tier_list.tier_list_elements.find_by!(element_id: element_id).rank

    patch_layout("A" => [], TierList::UNRANKED => [element_id])
    assert_response :success
    assert_equal TierList::UNRANKED, @tier_list.tier_list_elements.find_by!(element_id: element_id).rank
  end

  test "не сохраняет элемент другого пользователя" do
    other_user = User.create!(username: "other_layout_owner", email: "other-layout-owner@example.com", password: "secret123")
    foreign_element = Element.create!(title: "Чужой", tier_list: other_user.tier_lists.create!(title: "Чужой список"))

    patch_layout("S" => [foreign_element.id])

    assert_response :unprocessable_entity
    assert_empty @tier_list.tier_list_elements
  end

  test "другой авторизованный пользователь не меняет чужой тирлист" do
    other_user = User.create!(username: "foreign_layout_user", email: "foreign-layout@example.com", password: "secret123")
    foreign_tier_list = other_user.tier_lists.create!(title: "Публичный список")
    element = Element.create!(title: "Чужой элемент", tier_list: foreign_tier_list)
    foreign_tier_list.tier_list_elements.create!(element: element, rank: TierList::UNRANKED, position: 0)

    patch tier_list_layout_path(tier_list_id: foreign_tier_list),
          params: { layout: TierList::ALL_RANKS.index_with { |rank| rank == "S" ? [element.id] : [] } }, as: :json

    assert_response :not_found
    assert_equal TierList::UNRANKED, element.tier_list_elements.find_by!(tier_list: foreign_tier_list).rank
  end

  test "неавторизованный пользователь не меняет раскладку" do
    delete logout_path

    patch tier_list_layout_path(tier_list_id: @tier_list),
          params: { layout: TierList::ALL_RANKS.index_with { [] } }, as: :json

    assert_redirected_to login_path
  end

  private

  def patch_layout(overrides = {})
    layout = TierList::ALL_RANKS.index_with { [] }.merge(overrides)
    patch tier_list_layout_path(tier_list_id: @tier_list), params: { layout: layout }, as: :json
  end

  def create_ranked_element(title, rank, position)
    element = Element.create!(title: title, tier_list: @tier_list)
    @tier_list.tier_list_elements.create!(element: element, rank: rank, position: position)
  end
end
