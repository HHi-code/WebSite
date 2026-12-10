require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "требует presence email" do
    user = User.new(password: "secret123")
    refute user.valid?
    assert user.errors[:email].any?
  end

  test "требует уникальность email" do
    User.create!(username: "existing", email: "existing@example.com", password: "secret123")
    user = User.new(username: "existing", email: "existing@example.com", password: "secret123")
    refute user.valid?
    assert user.errors[:email].any?
  end

  test "требует никнейм" do
    user = User.new(email: "missing-username@example.com", password: "secret123")
    refute user.valid?
    assert user.errors[:username].any?
  end

  test "проверяет длину и формат никнейма" do
    assert_not User.new(username: "ab", email: "short-name@example.com", password: "secret123").valid?
    assert_not User.new(username: "a" * 21, email: "long-name@example.com", password: "secret123").valid?
    assert_not User.new(username: "русский", email: "invalid-name@example.com", password: "secret123").valid?
    assert User.new(username: "Player_123", email: "valid-name@example.com", password: "secret123").valid?
  end

  test "запрещает дублирование никнейма без учета регистра" do
    User.create!(username: "Player123", email: "first-player@example.com", password: "secret123")
    duplicate = User.new(username: "player123", email: "second-player@example.com", password: "secret123")
    refute duplicate.valid?
    assert duplicate.errors[:username].any?
  end

  test "нормализует email к нижнему регистру и обрезает пробелы" do
    user = User.create!(username: "__User", email: "  User@Example.COM  ", password: "secret123")
    assert_equal "user@example.com", user.email
  end

  test "требует пароль минимум 6 символов" do
    user = User.new(username: "test", email: "test@example.com", password: "short")
    refute user.valid?
    assert user.errors[:password].any?
  end

  test "имеет viele каталогов с зависимым удалением" do
    user = User.create!(username: "user", email: "user@example.com", password: "secret123")
    catalog = user.catalogs.create!(name: "Каталог")
    user.destroy!
    refute Catalog.exists?(catalog.id)
  end

  test "имеет wiele тирлистов с зависимым удалением" do
    user = User.create!(username: "user", email: "user@example.com", password: "secret123")
    tier_list = user.tier_lists.create!(title: "Тирлист")
    user.destroy!
    refute TierList.exists?(tier_list.id)
  end

  test "element_ids возвращает ID элементов из каталогов и тирлистов" do
    user = User.create!(username: "user", email: "user@example.com", password: "secret123")
    catalog = user.catalogs.create!(name: "Каталог")
    catalog_element = catalog.elements.create!(title: "Элемент каталога", rating: 5)
    tier_list = user.tier_lists.create!(title: "Тирлист")
    tier_list_element = tier_list.elements.create!(title: "Элемент тирлиста")

    ids = user.element_ids
    assert_includes ids, catalog_element.id
    assert_includes ids, tier_list_element.id
  end

  test "element_ids не возвращает элементы других пользователей" do
    user = User.create!(username: "user", email: "user@example.com", password: "secret123")
    other_user = User.create!(username: "other", email: "other@example.com", password: "secret123")
    other_catalog = other_user.catalogs.create!(name: "Чужой каталог")
    other_element = other_catalog.elements.create!(title: "Чужой элемент", rating: 5)

    ids = user.element_ids
    refute_includes ids, other_element.id
  end
end
