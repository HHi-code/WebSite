require "test_helper"

class TierListElementsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "tier_list_owner", email: "tier-list-owner@example.com", password: "secret123")
    post login_path, params: { email: @user.email, password: "secret123" }

    @tier_list = @user.tier_lists.create!(title: "Мой тирлист")
    @catalog = @user.catalogs.create!(name: "Мой каталог")
    @source_elements = [
      @catalog.elements.create!(title: "Элемент 1", rating: 5),
      @catalog.elements.create!(title: "Элемент 2", rating: 7)
    ]
  end

  test "импорт добавляет элементы в Unranked с последовательными позициями" do
    post_import

    assert_response :success
    placements = @tier_list.tier_list_elements.unranked.ordered
    assert_equal @source_elements.map(&:title), placements.map { |placement| placement.element.title }
    assert_equal [0, 1], placements.map(&:position)
    assert_select "turbo-stream[action=replace][target=tier-content]", count: 1
    assert_select "turbo-stream[action=append]", count: 0
  end

  test "импорт добавляет новые элементы после существующих и не меняет текущие размещения" do
    existing_unranked = create_tier_list_element("Уже не распределён", rank: TierList::UNRANKED, position: 4)
    existing_ranked = create_tier_list_element("Уже в ранге", rank: "A", position: 0)

    post_import

    assert_response :success
    assert_equal [TierList::UNRANKED, 4], [existing_unranked.reload.rank, existing_unranked.position]
    assert_equal ["A", 0], [existing_ranked.reload.rank, existing_ranked.position]

    imported = @tier_list.tier_list_elements.unranked.ordered.where.not(id: existing_unranked.id)
    assert_equal [5, 6], imported.map(&:position)
  end

  test "создание элемента добавляет его после последней позиции Unranked" do
    create_tier_list_element("Уже не распределён", rank: TierList::UNRANKED, position: 3)

    post tier_list_elements_path(tier_list_id: @tier_list),
         params: { element: { title: "Новый элемент" } },
         headers: turbo_stream_headers

    assert_response :success
    new_placement = @tier_list.tier_list_elements.unranked.ordered.last
    assert_equal "Новый элемент", new_placement.element.title
    assert_equal 4, new_placement.position
    assert_select "turbo-stream[action=replace][target=tier-content]", count: 1
  end

  test "ручное создание не допускает название, совпадающее без учёта регистра и пробелов" do
    existing = create_tier_list_element("Интерстеллар", rank: TierList::UNRANKED, position: 0)

    assert_no_difference -> { @tier_list.tier_list_elements.count } do
      post tier_list_elements_path(tier_list_id: @tier_list),
           params: { element: { title: "  иНТЕРСТЕЛЛАР  " } },
           headers: turbo_stream_headers
    end

    assert_response :unprocessable_entity
    assert_select "#tier-element-form .error-messages", text: /Элемент с таким названием уже существует в этом тирлисте\./
    assert_equal "Интерстеллар", existing.element.reload.title
  end

  test "у нового тирлиста остаётся пустая область для элементов" do
    get tier_list_path(@tier_list)

    assert_response :success
    assert_select "#tier-unranked-zone"
    assert_select "#tier-unranked-zone .tier-card", count: 0
  end

  test "неудачное создание элемента оставляет тирлист и размещения без изменений" do
    post tier_list_elements_path(tier_list_id: @tier_list),
         params: { element: { title: "" } },
         headers: turbo_stream_headers

    assert_response :unprocessable_entity
    assert_empty @tier_list.tier_list_elements
  end

  test "повторный импорт не создаёт дубликаты" do
    post_import
    assert_response :success

    assert_no_difference -> { @tier_list.tier_list_elements.count } do
      post_import
    end

    assert_response :success
    assert_equal 2, @tier_list.tier_list_elements.unranked.count
  end

  test "импорт пропускает ручные элементы и названия с разным регистром и пробелами" do
    create_tier_list_element("  Элемент 1  ", rank: "A", position: 0)

    post_import

    assert_response :success
    assert_equal ["  Элемент 1  ", "Элемент 2"], @tier_list.elements.order(:id).map(&:title)
    assert_select "turbo-stream[action=update][target=tier-save-status]", text: /Импортировано: 1 элементов\. Пропущено: 1/
  end

  test "импортирует только один элемент при дублях в исходном каталоге" do
    @catalog.elements.create!(title: " элемент 1 ", rating: 4)
    @catalog.elements.create!(title: "ЭЛЕМЕНТ 1", rating: 6)

    post_import

    assert_response :success
    assert_equal 2, @tier_list.tier_list_elements.count
    assert_equal 1, @tier_list.elements.where(title: "Элемент 1").count
    assert_select "turbo-stream[action=update][target=tier-save-status]", text: /Импортировано: 2 элементов\. Пропущено: 2/
  end

  test "импорт всех дубликатов показывает понятный результат" do
    create_tier_list_element("ЭЛЕМЕНТ 1", rank: "S", position: 0)
    create_tier_list_element(" элемент 2 ", rank: "B", position: 0)

    post_import

    assert_response :success
    assert_equal 2, @tier_list.tier_list_elements.count
    assert_select "turbo-stream[action=update][target=tier-save-status]", text: "Новых элементов для импорта нет. Все элементы уже присутствуют в тирлисте."
  end

  test "успешный импорт пустого каталога не создаёт размещений" do
    @source_elements.each(&:destroy!)

    post_import

    assert_response :success
    assert_empty @tier_list.tier_list_elements

    get tier_list_path(@tier_list)
    assert_select "#tier-unranked-zone"
    assert_select "#tier-unranked-zone .tier-card", count: 0
  end

  test "ранжированный элемент отображается в своей области" do
    create_tier_list_element("Элемент в ранге", rank: "S", position: 0)

    get tier_list_path(@tier_list)

    assert_response :success
    assert_select ".tier-row .tier-card", count: 1
    assert_select "#tier-unranked-zone .tier-card", count: 0
  end

  test "после удаления всех элементов нераспределённая область остаётся пустой" do
    placement = create_tier_list_element("Последний элемент", rank: TierList::UNRANKED, position: 0)

    delete tier_list_element_path(tier_list_id: @tier_list, id: placement.element_id),
           headers: { "ACCEPT" => "application/json" }

    assert_response :success
    assert_empty @tier_list.tier_list_elements.unranked

    get tier_list_path(@tier_list)

    assert_response :success
    assert_select "#tier-unranked-zone"
    assert_select "#tier-unranked-zone .tier-card", count: 0
  end

  test "удаление разрешено из Unranked и каждого ранга" do
    TierList::ALL_RANKS.each_with_index do |rank, index|
      placement = create_tier_list_element("Элемент #{index}", rank: rank, position: index)

      delete_element(placement.element_id)

      assert_response :success, "не удалось удалить элемент из ранга #{rank}"
      assert_not TierListElement.exists?(placement.id)
    end
  end

  test "удаление ранжированной карточки пересчитывает позиции, сохраняя порядок" do
    first = create_tier_list_element("Первый", rank: "A", position: 2)
    removed = create_tier_list_element("Удаляемый", rank: "A", position: 5)
    last = create_tier_list_element("Последний", rank: "A", position: 8)

    delete_element(removed.element_id)

    assert_response :success
    remaining = @tier_list.tier_list_elements.where(rank: "A").ordered
    assert_equal [first.id, last.id], remaining.map(&:id)
    assert_equal [0, 1], remaining.map(&:position)

    get tier_list_path(@tier_list)
    assert_response :success
    assert_select '.tier-rank-label[data-rank="A"]', text: "A"
    assert_select ".tier-row .tier-card", count: 2
  end

  test "кнопка удаления отображается у элементов рангов" do
    TierList::RANKS.each_with_index do |rank, index|
      create_tier_list_element("Элемент #{rank}", rank: rank, position: index)
    end

    get tier_list_path(@tier_list)

    assert_response :success
    assert_select ".tier-card-delete", count: TierList::RANKS.size
  end

  test "удаление импортированного элемента из ранга не удаляет источник каталога" do
    post_import
    imported = @tier_list.elements.find_by!(title: @source_elements.first.title)
    placement = imported.tier_list_elements.find_by!(tier_list: @tier_list)
    placement.update!(rank: "S", position: 0)

    delete_element(imported.id)

    assert_response :success
    assert_not Element.exists?(imported.id)
    assert Element.exists?(@source_elements.first.id)
    assert @catalog.elements.exists?(@source_elements.first.id)
  end

  test "удаление размещения каталожного элемента сохраняет сам элемент" do
    source_element = @source_elements.first
    placement = @tier_list.tier_list_elements.create!(element: source_element, rank: "F", position: 0)

    delete_element(source_element.id)

    assert_response :success
    assert_not TierListElement.exists?(placement.id)
    assert Element.exists?(source_element.id)
    assert @catalog.elements.exists?(source_element.id)
  end

  test "нельзя удалить элемент, принадлежащий другому пользователю и тирлисту" do
    other_user = User.create!(username: "other_tier_list_owne", email: "other-tier-list-owner@example.com", password: "secret123")
    other_tier_list = other_user.tier_lists.create!(title: "Чужой тирлист")
    foreign_element = Element.create!(title: "Чужой элемент", tier_list: other_tier_list)
    foreign_placement = @tier_list.tier_list_elements.create!(element: foreign_element, rank: "B", position: 0)

    delete_element(foreign_element.id)

    assert_response :forbidden
    assert TierListElement.exists?(foreign_placement.id)
    assert Element.exists?(foreign_element.id)
  end

  test "ID элемента из другого тирлиста не удаляет чужое размещение" do
    other_tier_list = @user.tier_lists.create!(title: "Другой тирлист")
    other_element = Element.create!(title: "Элемент другого тирлиста", tier_list: other_tier_list)
    other_placement = other_tier_list.tier_list_elements.create!(element: other_element, rank: "D", position: 0)

    delete_element(other_element.id)

    assert_response :not_found
    assert TierListElement.exists?(other_placement.id)
    assert Element.exists?(other_element.id)
  end

  test "импорт из чужого каталога завершается ошибкой без изменений" do
    other_user = User.create!(username: "other_owner", email: "other-owner@example.com", password: "secret123")
    other_catalog = other_user.catalogs.create!(name: "Чужой каталог")

    assert_no_difference -> { @tier_list.tier_list_elements.count } do
      post import_tier_list_elements_path(tier_list_id: @tier_list),
           params: { catalog_id: other_catalog.id },
           headers: turbo_stream_headers
    end

    assert_response :not_found
    assert_empty @tier_list.tier_list_elements
  end

  private

  def post_import
    post import_tier_list_elements_path(tier_list_id: @tier_list),
         params: { catalog_id: @catalog.id },
         headers: turbo_stream_headers
  end

  def delete_element(element_id)
    delete tier_list_element_path(tier_list_id: @tier_list, id: element_id),
           headers: { "ACCEPT" => "application/json" }
  end

  def turbo_stream_headers
    { "ACCEPT" => Mime[:turbo_stream].to_s }
  end

  def create_tier_list_element(title, rank:, position:)
    element = Element.create!(title: title, tier_list: @tier_list)
    @tier_list.tier_list_elements.create!(element: element, rank: rank, position: position)
  end
end
