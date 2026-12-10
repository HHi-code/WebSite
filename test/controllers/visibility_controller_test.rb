require "test_helper"

class VisibilityControllerTest < ActionDispatch::IntegrationTest
  setup do
    @owner = User.create!(username: "visibility_owner", email: "visibility-owner@example.com", password: "secret123")
    @visitor = User.create!(username: "visibility_visitor", email: "visibility-visitor@example.com", password: "secret123")
    @catalog = @owner.catalogs.create!(name: "Публичный каталог")
    @tier_list = @owner.tier_lists.create!(title: "Публичный тирлист")
  end

  test "новые каталоги и тирлисты публичны по умолчанию" do
    assert Catalog.new.is_public?
    assert TierList.new.is_public?
    assert @catalog.is_public?
    assert @tier_list.is_public?
    assert_equal true, Catalog.column_defaults["is_public"]
    assert_equal true, TierList.column_defaults["is_public"]
  end

  test "владелец переключает публичность каталога без перезагрузки" do
    login_as(@owner)

    patch visibility_catalog_path(@catalog), headers: turbo_stream_headers

    assert_response :success
    assert_not @catalog.reload.is_public?
    assert_select "turbo-stream[action=replace][target=catalog-visibility]"
    assert_select ".visibility-toggle--private", text: /Приватный/

    patch visibility_catalog_path(@catalog), headers: turbo_stream_headers

    assert_response :success
    assert @catalog.reload.is_public?
  end

  test "другой пользователь видит публичный каталог, но не приватный" do
    @catalog.update!(is_public: false)
    login_as(@visitor)

    get catalog_path(@catalog)
    assert_redirected_to root_path

    @catalog.update!(is_public: true)
    get catalog_path(@catalog)

    assert_response :success
    assert_select "h1.catalog-title-page", text: @catalog.name
    assert_select ".visibility-toggle", count: 0
  end

  test "другой пользователь не может менять публичность каталога" do
    @catalog.update!(is_public: true)
    login_as(@visitor)

    patch visibility_catalog_path(@catalog)

    assert_response :not_found
    assert @catalog.reload.is_public?
  end

  test "владелец переключает публичность тирлиста" do
    login_as(@owner)

    patch visibility_tier_list_path(@tier_list), headers: turbo_stream_headers

    assert_response :success
    assert_not @tier_list.reload.is_public?
    assert_select "turbo-stream[action=replace][target=tier-list-visibility]"

    patch visibility_tier_list_path(@tier_list), headers: turbo_stream_headers

    assert_response :success
    assert @tier_list.reload.is_public?
  end

  test "другой пользователь видит публичный тирлист, но не приватный" do
    @tier_list.update!(is_public: false)
    login_as(@visitor)

    get tier_list_path(@tier_list)
    assert_redirected_to tier_lists_path

    @tier_list.update!(is_public: true)
    get tier_list_path(@tier_list)

    assert_response :success
    assert_select "h1.tier-editor-title", text: @tier_list.title
    assert_select ".visibility-toggle", count: 0
    assert_select ".tier-add-element", count: 0
    assert_select ".tier-import-element", count: 0
  end

  test "другой пользователь не может менять публичность тирлиста" do
    @tier_list.update!(is_public: true)
    login_as(@visitor)

    patch visibility_tier_list_path(@tier_list)

    assert_response :not_found
    assert @tier_list.reload.is_public?
  end

  private

  def login_as(user)
    post login_path, params: { email: user.email, password: "secret123" }
  end

  def turbo_stream_headers
    { "ACCEPT" => Mime[:turbo_stream].to_s }
  end
end
