require "test_helper"
require "base64"

class ProfilesControllerTest < ActionDispatch::IntegrationTest
  PNG_DATA = Base64.decode64("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+/l8sAAAAASUVORK5CYII=").freeze

  setup do
    @user = User.create!(username: "alice", email: "alice@example.com", password: "secret123")
    post login_path, params: { email: @user.email, password: "secret123" }
  end

  test "авторизованный пользователь открывает страницу своего профиля" do
    get profile_path

    assert_response :success
    assert_select "h1", "Мой профиль"
    assert_select ".profile-email", @user.username
    assert_select ".user-avatar-initials", "AL"
  end

  test "неавторизованный пользователь перенаправляется со страницы профиля" do
    delete logout_path

    get profile_path

    assert_redirected_to login_path
  end

  test "пользователь загружает изображение, которое сохраняется для последующих запросов" do
    patch profile_path, params: { user: { avatar: upload_avatar } }

    assert_redirected_to profile_path
    assert @user.reload.avatar.attached?
    blob = @user.avatar.blob
    assert blob.service.exist?(blob.key)

    delete logout_path
    post login_path, params: { email: @user.email, password: "secret123" }
    get profile_path

    assert_response :success
    assert_select ".user-avatar-image[src]"
    assert_select ".profile-delete"
    get root_path
    assert_select ".sidebar .user-avatar-image[src]"
  end

  test "пользователь заменяет фотографию без дублирующего прикрепления" do
    @user.avatar.attach(upload_avatar)
    old_blob_id = @user.avatar.blob.id

    patch profile_path, params: { user: { avatar: upload_avatar(filename: "replacement.png") } }

    assert_redirected_to profile_path
    @user.reload
    assert_not_equal old_blob_id, @user.avatar.blob.id
    assert_equal 1, ActiveStorage::Attachment.where(record: @user, name: "avatar").count
  end

  test "пользователь удаляет фотографию" do
    @user.avatar.attach(upload_avatar)
    blob = @user.avatar.blob

    delete avatar_profile_path

    assert_redirected_to profile_path
    assert_not @user.reload.avatar.attached?
    assert_not ActiveStorage::Blob.exists?(blob.id)
    assert_not blob.service.exist?(blob.key)
    get profile_path
    assert_select ".user-avatar-initials", "AL"
    assert_select ".profile-delete", count: 0
  end

  test "отклоняет неподдерживаемый формат и сообщает об ошибке по-русски" do
    upload = upload_avatar(contents: "#!/bin/sh\necho unsafe", filename: "script.exe", content_type: "application/x-msdownload")

    patch profile_path, params: { user: { avatar: upload } }

    assert_response :unprocessable_entity
    assert_match "Фотография профиля должна быть изображением JPEG, PNG или WebP.", response.body
    assert_not @user.reload.avatar.attached?
  end

  test "не доверяет MIME-типу из браузера, если содержимое не является изображением" do
    spoofed_upload = upload_avatar(contents: "MZ executable payload", filename: "payload.png", content_type: "image/png")

    patch profile_path, params: { user: { avatar: spoofed_upload } }

    assert_response :unprocessable_entity
    assert_match "Фотография профиля должна быть изображением JPEG, PNG или WebP.", response.body
    assert_not @user.reload.avatar.attached?
  end

  test "отклоняет фотографию размером больше пяти мегабайт" do
    oversized_png = PNG_DATA + ("x" * (User::MAX_AVATAR_SIZE + 1 - PNG_DATA.bytesize))

    patch profile_path, params: { user: { avatar: upload_avatar(contents: oversized_png) } }

    assert_response :unprocessable_entity
    assert_match "Размер фотографии профиля не должен превышать 5 МБ.", response.body
    assert_not @user.reload.avatar.attached?
  end

  test "ID и параметры другого пользователя не позволяют изменить его фотографию" do
    other_user = User.create!(username: "bob", email: "bob@example.com", password: "secret123")

    patch "/profile/#{other_user.id}", params: { user: { id: other_user.id, avatar: upload_avatar } }

    assert_response :not_found
    assert_not other_user.reload.avatar.attached?
    assert_not @user.reload.avatar.attached?
  end

  test "ссылка на карточке пользователя ведёт на страницу профиля" do
    get root_path

    assert_response :success
    assert_select ".sidebar-user-link[href=?]", profile_path
  end

  private

  def upload_avatar(contents: PNG_DATA, filename: "avatar.png", content_type: "image/png")
    Rack::Test::UploadedFile.new(StringIO.new(contents), content_type, original_filename: filename)
  end
end
