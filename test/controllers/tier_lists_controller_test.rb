require "test_helper"

class TierListsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "tier_list_owner", email: "tier-list-owner@example.com", password: "secret123")
    post login_path, params: { email: @user.email, password: "secret123" }
    @tier_list = @user.tier_lists.create!(title: "Мой тирлист")
  end

  test "пользователь удаляет свой тирлист и его неиспользуемые элементы" do
    element = Element.create!(title: "Только в тирлисте", tier_list: @tier_list)
    placement = @tier_list.tier_list_elements.create!(element: element, rank: "S", position: 0)

    delete tier_list_path(@tier_list), headers: turbo_stream_headers

    assert_response :success
    assert_not TierList.exists?(@tier_list.id)
    assert_not TierListElement.exists?(placement.id)
    assert_not Element.exists?(element.id)
    assert_select "turbo-stream[action=remove][target=tier_list_#{@tier_list.id}]"
  end

  test "тирлист удаляется вместе с собственными размещениями, но сохраняет элемент в другом тирлисте" do
    other_tier_list = @user.tier_lists.create!(title: "Другой тирлист")
    shared_element = Element.create!(title: "Используется в двух списках", tier_list: @tier_list)
    @tier_list.tier_list_elements.create!(element: shared_element, rank: "A", position: 0)
    other_placement = other_tier_list.tier_list_elements.create!(element: shared_element, rank: "B", position: 2)

    delete tier_list_path(@tier_list), headers: turbo_stream_headers

    assert_response :success
    assert_not TierList.exists?(@tier_list.id)
    assert Element.exists?(shared_element.id)
    assert_equal other_tier_list.id, shared_element.reload.tier_list_id
    assert TierListElement.exists?(other_placement.id)
  end

  test "удаление тирлиста не удаляет элемент исходного каталога" do
    catalog = @user.catalogs.create!(name: "Источник")
    source_element = catalog.elements.create!(title: "Элемент источника", rating: 6)
    placement = @tier_list.tier_list_elements.create!(element: source_element, rank: "F", position: 0)

    delete tier_list_path(@tier_list), headers: turbo_stream_headers

    assert_response :success
    assert_not TierListElement.exists?(placement.id)
    assert Element.exists?(source_element.id)
    assert_equal catalog.id, source_element.reload.catalog_id
    assert Catalog.exists?(catalog.id)
  end

  test "нельзя удалить тирлист другого пользователя" do
    other_user = User.create!(username: "other_tier_list_owne", email: "other-tier-list-owner@example.com", password: "secret123")
    foreign_tier_list = other_user.tier_lists.create!(title: "Чужой тирлист")

    delete tier_list_path(foreign_tier_list), headers: turbo_stream_headers

    assert_response :not_found
    assert TierList.exists?(foreign_tier_list.id)
  end

  test "карточка тирлиста содержит отдельную кнопку удаления и подтверждение" do
    get tier_lists_path

    assert_response :success
    assert_select "#tier_list_#{@tier_list.id} > a.catalog-card-link", count: 1
    assert_select "#tier_list_#{@tier_list.id} > form.collection-delete-form button[type=button]", count: 1
    assert_select "[data-modal-target=deleteOverlay]"
    assert_select "[data-action='modal#closeDeleteConfirmation']", text: "Отмена"
    assert_select "[data-action='modal#confirmDelete']", text: "Удалить"
  end

  test "боковое меню содержит доступный переключатель темы" do
    get tier_list_path(@tier_list)

    assert_response :success
    assert_select "html[data-theme='dark']"
    assert_select "[data-controller='theme']"
    assert_select "button.theme-toggle[role='switch'][aria-checked='false']"
    assert_select "button.theme-toggle[data-action='theme#toggle']"
  end

  test "владелец получает Stimulus-настройки для drag-and-drop" do
    element = Element.create!(title: "Элемент для drag-and-drop", tier_list: @tier_list)
    @tier_list.tier_list_elements.create!(element: element, rank: TierList::UNRANKED, position: 0)
    get tier_list_path(@tier_list)

    assert_response :success
    assert_select "[data-controller~='tier-list']"
    assert_select "[data-tier-list-url-value=?]", tier_list_layout_path(@tier_list)
    assert_select ".tier-card[data-tier-list-target='card']"
  end

  test "посетитель чужого тирлиста не получает drag-and-drop контроллер" do
    other_user = User.create!(username: "public_viewer", email: "public-viewer@example.com", password: "secret123")
    post logout_path
    post login_path, params: { email: other_user.email, password: "secret123" }

    get tier_list_path(@tier_list)

    assert_response :success
    assert_select "[data-controller~='tier-list']", count: 0
    assert_select "[data-action*='tier-list#startDrag']", count: 0
    assert_select ".tier-add-element", count: 0
    assert_select ".tier-import-element", count: 0
  end

  test "удаление последнего тирлиста оставляет список доступным" do
    delete tier_list_path(@tier_list), headers: turbo_stream_headers

    assert_response :success
    assert_not TierList.exists?(@tier_list.id)

    get tier_lists_path

    assert_response :success
    assert_select ".tier-lists-empty"
  end

  private

  def turbo_stream_headers
    { "ACCEPT" => Mime[:turbo_stream].to_s }
  end
end
