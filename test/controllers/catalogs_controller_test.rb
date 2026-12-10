require "test_helper"

class CatalogsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "catalog_owner", email: "catalog-owner@example.com", password: "secret123")
    post login_path, params: { email: @user.email, password: "secret123" }
    @catalog = @user.catalogs.create!(name: "Мой каталог")
  end

  test "пользователь удаляет свой каталог и его неиспользуемые элементы" do
    unused_element = @catalog.elements.create!(title: "Только в каталоге", rating: 5)

    delete catalog_path(@catalog), headers: turbo_stream_headers

    assert_response :success
    assert_not Catalog.exists?(@catalog.id)
    assert_not Element.exists?(unused_element.id)
    assert_select "turbo-stream[action=remove][target=catalog_#{@catalog.id}]"
  end

  test "удаление каталога сохраняет его элементы, уже размещённые в тирлисте" do
    tier_list = @user.tier_lists.create!(title: "Мой тирлист")
    source_element = @catalog.elements.create!(title: "Используется в тирлисте", rating: 7)
    placement = tier_list.tier_list_elements.create!(element: source_element, rank: "A", position: 0)

    delete catalog_path(@catalog), headers: turbo_stream_headers

    assert_response :success
    assert_not Catalog.exists?(@catalog.id)
    assert Element.exists?(source_element.id)
    assert_nil source_element.reload.catalog_id
    assert_equal tier_list.id, source_element.tier_list_id
    assert TierListElement.exists?(placement.id)

    delete tier_list_element_path(tier_list_id: tier_list, id: source_element.id),
           headers: { "ACCEPT" => "application/json" }

    assert_response :success
    assert_not Element.exists?(source_element.id)
  end

  test "нельзя удалить каталог другого пользователя" do
    other_user = User.create!(username: "other_catalog_owner", email: "other-catalog-owner@example.com", password: "secret123")
    other_catalog = other_user.catalogs.create!(name: "Чужой каталог")

    delete catalog_path(other_catalog), headers: turbo_stream_headers

    assert_response :not_found
    assert Catalog.exists?(other_catalog.id)
  end

  test "карточка каталога содержит кнопку удаления отдельно от ссылки и диалог подтверждения" do
    get root_path

    assert_response :success
    assert_select "#catalog_#{@catalog.id} > a.catalog-card-link", count: 1
    assert_select "#catalog_#{@catalog.id} > form.collection-delete-form button[type=button]", count: 1
    assert_select "[data-modal-target=deleteOverlay]"
    assert_select "[data-modal-target=deleteMessage]"
    assert_select "[data-action='modal#closeDeleteConfirmation']", text: "Отмена"
    assert_select "[data-action='modal#confirmDelete']", text: "Удалить"
  end

  test "удаление последнего каталога возвращает рабочую главную страницу" do
    delete catalog_path(@catalog), headers: turbo_stream_headers

    assert_response :success
    assert_not Catalog.exists?(@catalog.id)

    get root_path

    assert_response :success
  end

  test "страница каталога продолжает показывать карточки, оценки и кнопку создания" do
    5.times do |index|
      @catalog.elements.create!(title: "Элемент #{index + 1}", rating: index + 1)
    end

    get catalog_path(@catalog)

    assert_response :success
    assert_select ".catalog-elements-header h2", text: "Элементы каталога"
    assert_select ".catalog-elements-header button", text: /Создать элемент/
    assert_select ".elements-grid > .element-card-item > a.element-card", count: 5
    assert_select ".elements-grid .element-rating", count: 5
  end

  private

  def turbo_stream_headers
    { "ACCEPT" => Mime[:turbo_stream].to_s }
  end
end
