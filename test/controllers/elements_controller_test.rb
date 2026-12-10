require "test_helper"

class ElementsControllerTest < ActionDispatch::IntegrationTest
  setup do
    @user = User.create!(username: "element_owner", email: "element-owner@example.com", password: "secret123")
    post login_path, params: { email: @user.email, password: "secret123" }
    @catalog = @user.catalogs.create!(name: "Мой каталог")
  end

  test "пользователь удаляет свой элемент из каталога" do
    element = @catalog.elements.create!(title: "Удаляемый", rating: 5)

    delete catalog_element_path(@catalog, element), headers: turbo_stream_headers

    assert_response :success
    assert_not Element.exists?(element.id)
    assert Catalog.exists?(@catalog.id)
    assert_select "turbo-stream[action=remove][target=element_#{element.id}]"
  end

  test "обычный HTML-запрос удаления перенаправляет на страницу каталога" do
    element = @catalog.elements.create!(title: "Удаляемый", rating: 5)

    delete catalog_element_path(@catalog, element)

    assert_redirected_to catalog_path(@catalog)
    assert_not Element.exists?(element.id)
  end

  test "пользователь открывает форму редактирования своего элемента с текущими значениями" do
    element = @catalog.elements.create!(title: "Старое название", description: "Старое описание", rating: 7)

    get edit_catalog_element_path(@catalog, element)

    assert_response :success
    assert_select "form[action=?]", catalog_element_path(@catalog, element)
    assert_select "input[name='element[title]'][value='Старое название']"
    assert_select "textarea[name='element[description]']", text: "Старое описание"
    assert_select "input[name='element[rating]'][value='7']"
    assert_select "button.rating-star.star-active", count: 7
    assert_select "input[type=file][name='element[image]']"
    assert_select "a", text: "Отмена", href: catalog_element_path(@catalog, element)
  end

  test "пользователь изменяет данные элемента без изменения изображения" do
    element = @catalog.elements.create!(title: "Старое", description: "Описание", rating: 3)

    patch catalog_element_path(@catalog, element), params: {
      element: { title: "Новое", description: "Новое описание", rating: 9 }
    }

    assert_redirected_to catalog_element_path(@catalog, element)
    element.reload
    assert_equal "Новое", element.title
    assert_equal "Новое описание", element.description
    assert_equal 9, element.rating
    assert_not element.image.attached?
  end

  test "пользователь заменяет изображение элемента" do
    element = @catalog.elements.create!(title: "Изображение", rating: 5)
    element.image.attach(uploaded_image("old.png"))
    old_blob_id = element.image.blob.id

    patch catalog_element_path(@catalog, element), params: {
      element: { title: element.title, description: "", rating: 6, image: uploaded_image("new.png") }
    }

    assert_redirected_to catalog_element_path(@catalog, element)
    element.reload
    assert element.image.attached?
    assert_not_equal old_blob_id, element.image.blob.id
    assert_equal "new.png", element.image.filename.to_s
  end

  test "пользователь удаляет изображение элемента без удаления самого элемента" do
    element = @catalog.elements.create!(title: "Без изображения", rating: 5)
    element.image.attach(uploaded_image("remove.png"))
    blob = element.image.blob

    patch catalog_element_path(@catalog, element), params: {
      element: { title: element.title, description: element.description, rating: element.rating, remove_image: "1" }
    }

    assert_redirected_to catalog_element_path(@catalog, element)
    assert element.reload.persisted?
    assert_not element.image.attached?
    assert_not ActiveStorage::Blob.exists?(blob.id)
  end

  test "ошибка валидации оставляет форму открытой с введёнными значениями" do
    element = @catalog.elements.create!(title: "Старое", description: "Описание", rating: 4)

    patch catalog_element_path(@catalog, element), params: {
      element: { title: "", description: "Новое описание", rating: 8 }
    }

    assert_response :unprocessable_entity
    assert_select ".element-edit-errors"
    assert_select "input[name='element[title]'][value='']"
    assert_select "textarea[name='element[description]']", text: "Новое описание"
    assert_select "input[name='element[rating]'][value='8']"
    assert_equal "Старое", element.reload.title
  end

  test "редактирование не меняет импортированную копию элемента в тирлисте" do
    tier_list = @user.tier_lists.create!(title: "Тирлист")
    source = @catalog.elements.create!(title: "Источник", description: "Оригинал", rating: 8)
    post import_tier_list_elements_path(tier_list), params: { catalog_id: @catalog.id }, headers: turbo_stream_headers
    copy = tier_list.elements.find_by!(title: "Источник")

    patch catalog_element_path(@catalog, source), params: {
      element: { title: "Изменённый источник", description: "Изменено", rating: 2 }
    }

    assert_redirected_to catalog_element_path(@catalog, source)
    assert_equal "Изменённый источник", source.reload.title
    assert_equal "Источник", copy.reload.title
    assert_nil copy.description
    assert_equal 0, copy.rating
    assert TierListElement.exists?(tier_list: tier_list, element: copy)
  end

  test "нельзя открыть или изменить чужой элемент" do
    other_user = User.create!(username: "edit_other_owner", email: "edit-other-owner@example.com", password: "secret123")
    other_catalog = other_user.catalogs.create!(name: "Чужой каталог")
    foreign_element = other_catalog.elements.create!(title: "Чужой", rating: 5)

    get edit_catalog_element_path(other_catalog, foreign_element)
    assert_response :not_found

    patch catalog_element_path(other_catalog, foreign_element), params: {
      element: { title: "Подмена", description: "", rating: 1 }
    }
    assert_response :not_found
    assert_equal "Чужой", foreign_element.reload.title
  end

  test "страница элемента и карточка каталога показывают изображение и кнопку изменения" do
    element = @catalog.elements.create!(title: "С изображением", rating: 6)
    element.image.attach(uploaded_image("cover.png"))

    get catalog_element_path(@catalog, element)

    assert_response :success
    assert_select "a.btn.btn-primary", text: "Изменить", href: edit_catalog_element_path(@catalog, element)
    assert_select ".element-detail-image[src]"

    get catalog_path(@catalog)

    assert_select "#element_#{element.id} .element-cover-image[src]"
  end

  test "карточка элемента содержит кнопку удаления вне ссылки и диалог подтверждения" do
    element = @catalog.elements.create!(title: "Карточка", rating: 4)

    get catalog_path(@catalog)

    assert_response :success
    assert_select "#element_#{element.id} > a.element-card", count: 1
    assert_select "#element_#{element.id} a.element-card button", count: 0
    assert_select "#element_#{element.id} > form.collection-delete-form[action=?]", catalog_element_path(@catalog, element) do
      assert_select "button[type=button][data-action='click->modal#requestDelete']" do |buttons|
        assert_equal "Вы действительно хотите удалить этот элемент из каталога?", buttons.first["data-delete-message"]
      end
    end
    assert_select "[data-modal-target=deleteOverlay]"
    assert_select "[data-action='modal#closeDeleteConfirmation']", text: "Отмена"
    assert_select "[data-action='modal#confirmDelete']", text: "Удалить"
  end

  test "удаление элемента не удаляет его копию, импортированную в тирлист" do
    tier_list = @user.tier_lists.create!(title: "Тирлист")
    source = @catalog.elements.create!(title: "Фильм", rating: 8)
    post import_tier_list_elements_path(tier_list), params: { catalog_id: @catalog.id }, headers: turbo_stream_headers
    copy = tier_list.elements.find_by!(title: "Фильм")
    copy_attributes = copy.attributes.except("updated_at")

    delete catalog_element_path(@catalog, source), headers: turbo_stream_headers

    assert_response :success
    assert_not Element.exists?(source.id)
    assert_equal copy_attributes, copy.reload.attributes.except("updated_at")
    assert TierListElement.exists?(tier_list: tier_list, element: copy)
  end

  test "элемент, размещённый в тирлисте, отделяется от каталога и остаётся в тирлисте" do
    tier_list = @user.tier_lists.create!(title: "Тирлист")
    element = @catalog.elements.create!(title: "Размещённый", rating: 6)
    placement = tier_list.tier_list_elements.create!(element: element, rank: "S", position: 0)

    delete catalog_element_path(@catalog, element), headers: turbo_stream_headers

    assert_response :success
    assert Element.exists?(element.id)
    element.reload
    assert_nil element.catalog_id
    assert_equal tier_list.id, element.tier_list_id
    assert TierListElement.exists?(placement.id)
  end

  test "удаление элемента с изображением удаляет файл, если элемент больше нигде не используется" do
    element = @catalog.elements.create!(title: "С картинкой", rating: 3)
    element.image.attach(io: StringIO.new("fake image"), filename: "cover.png", content_type: "image/png")
    blob = element.image.blob

    perform_enqueued_jobs do
      delete catalog_element_path(@catalog, element), headers: turbo_stream_headers
    end

    assert_response :success
    assert_not Element.exists?(element.id)
    assert_not ActiveStorage::Blob.exists?(blob.id)
  end

  test "элемент с изображением, оставшийся в тирлисте, сохраняет своё изображение" do
    tier_list = @user.tier_lists.create!(title: "Тирлист")
    element = @catalog.elements.create!(title: "С картинкой в тирлисте", rating: 3)
    element.image.attach(io: StringIO.new("fake image"), filename: "cover.png", content_type: "image/png")
    tier_list.tier_list_elements.create!(element: element, rank: "B", position: 0)
    blob = element.image.blob

    perform_enqueued_jobs do
      delete catalog_element_path(@catalog, element), headers: turbo_stream_headers
    end

    assert_response :success
    assert element.reload.image.attached?
    assert_equal blob.id, element.image.blob.id
    assert ActiveStorage::Blob.exists?(blob.id)
  end

  test "нельзя удалить элемент из чужого каталога" do
    other_user = User.create!(username: "other_element_owner", email: "other-element-owner@example.com", password: "secret123")
    other_catalog = other_user.catalogs.create!(name: "Чужой каталог")
    foreign_element = other_catalog.elements.create!(title: "Чужой элемент", rating: 2)

    delete catalog_element_path(other_catalog, foreign_element), headers: turbo_stream_headers

    assert_response :not_found
    assert Element.exists?(foreign_element.id)
  end

  test "нельзя удалить чужой элемент подменой id в своём каталоге" do
    other_user = User.create!(username: "swap_element_owner", email: "swap-element-owner@example.com", password: "secret123")
    other_catalog = other_user.catalogs.create!(name: "Чужой каталог")
    foreign_element = other_catalog.elements.create!(title: "Чужой элемент", rating: 2)

    delete catalog_element_path(@catalog, foreign_element), headers: turbo_stream_headers

    assert_response :not_found
    assert Element.exists?(foreign_element.id)
    assert_no_match "turbo-stream", response.body
  end

  test "отмена подтверждения не отправляет запрос и не удаляет элемент" do
    element = @catalog.elements.create!(title: "Останется", rating: 5)

    get catalog_path(@catalog)

    assert_response :success
    assert_select "#element_#{element.id}"
    assert Element.exists?(element.id)
  end

  test "удаление последнего элемента оставляет пустую сетку без ошибок" do
    element = @catalog.elements.create!(title: "Последний", rating: 5)

    delete catalog_element_path(@catalog, element), headers: turbo_stream_headers
    assert_response :success

    get catalog_path(@catalog)

    assert_response :success
    assert_select ".elements-grid .element-card-item", count: 0
  end

  test "удаление одного элемента не затрагивает остальные элементы каталога" do
    first = @catalog.elements.create!(title: "Первый", rating: 1, created_at: 3.minutes.ago)
    middle = @catalog.elements.create!(title: "Средний", rating: 2, created_at: 2.minutes.ago)
    last = @catalog.elements.create!(title: "Последний", rating: 3, created_at: 1.minute.ago)

    delete catalog_element_path(@catalog, middle), headers: turbo_stream_headers

    assert_response :success
    assert_not Element.exists?(middle.id)
    assert Element.exists?(first.id)
    assert Element.exists?(last.id)
    assert_equal "Первый", first.reload.title
    assert_equal 1, first.rating

    get catalog_path(@catalog)

    assert_select ".elements-grid > .element-card-item", count: 2
    assert_select ".elements-grid > .element-card-item:first-child", text: /Последний/
    assert_select ".elements-grid > .element-card-item:last-child", text: /Первый/
  end

  private

  def turbo_stream_headers
    { "ACCEPT" => Mime[:turbo_stream].to_s }
  end

  def uploaded_image(filename)
    Rack::Test::UploadedFile.new(StringIO.new("fake image content"), "image/png", original_filename: filename)
  end
end
