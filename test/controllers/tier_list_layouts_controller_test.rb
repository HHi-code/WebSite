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

  test "не сохраняет элемент другого пользователя" do
    other_user = User.create!(username: "other_layout_owner", email: "other-layout-owner@example.com", password: "secret123")
    foreign_element = Element.create!(title: "Чужой", tier_list: other_user.tier_lists.create!(title: "Чужой список"))

    patch_layout("S" => [foreign_element.id])

    assert_response :unprocessable_entity
    assert_empty @tier_list.tier_list_elements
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
