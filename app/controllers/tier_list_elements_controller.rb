class TierListElementsController < ApplicationController
  before_action :require_login

  # POST /tier_lists/:tier_list_id/elements
  # Создаёт элемент прямо внутри тирлиста (без перезагрузки страницы).
  def create
    @tier_list = current_user.tier_lists.find(params[:tier_list_id])
    @element = Element.new(element_params)
    @element.tier_list = @tier_list

    ActiveRecord::Base.transaction do
      @element.save!
      @tier_list.tier_list_elements.create!(
        element: @element,
        rank: TierList::UNRANKED,
        position: next_unranked_position
      )
    end
    broadcast_tier_list_update

    respond_to do |format|
      format.turbo_stream do
        unranked_count = @tier_list.tier_list_elements.unranked.count
        render turbo_stream: [
          turbo_stream.append("tier-unranked-zone", partial: "tier_lists/card", locals: { element: @element, show_delete: true }),
          turbo_stream.update("tier-unranked-count", unranked_count.to_s)
        ].compact
      end
    end
  rescue ActiveRecord::RecordInvalid
    respond_to do |format|
      format.turbo_stream do
        render turbo_stream: turbo_stream.update(
          "tier-element-form",
          partial: "tier_lists/element_modal_form",
          locals: { element: @element }
        ), status: :unprocessable_entity
      end
    end
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end

  # DELETE /tier_lists/:tier_list_id/elements/:id
  # Удаляет элемент из любого ранга, если он размещён в этом тирлисте и принадлежит пользователю.
  def destroy
    @tier_list = current_user.tier_lists.find(params[:tier_list_id])

    # Ищем размещение только в тирлисте текущего пользователя, независимо от ранга.
    placement = @tier_list.tier_list_elements.find_by(element_id: params[:id])

    unless placement
      render json: { error: "Элемент не найден в этом тирлисте" }, status: :not_found
      return
    end

    element = placement.element
    owned_catalog_element = element.catalog_id.present? && current_user.catalogs.exists?(id: element.catalog_id)
    owned_tier_list_element = element.tier_list_id.present? && current_user.tier_lists.exists?(id: element.tier_list_id)

    unless owned_catalog_element || owned_tier_list_element
      render json: { error: "Нельзя удалить элемент, который не принадлежит этому тирлисту" }, status: :forbidden
      return
    end

    deleted_rank = placement.rank
    ActiveRecord::Base.transaction do
      placement.destroy!

      # Удаляем элемент только если он принадлежит текущему тирлисту и нигде больше не используется.
      if element.catalog_id.blank? && element.tier_list_id == @tier_list.id && !element.tier_list_elements.exists?
        element.destroy!
      end

      # Сохраняем порядок оставшихся карточек без повторяющихся позиций.
      @tier_list.tier_list_elements.where(rank: deleted_rank).ordered.each_with_index do |remaining, position|
        remaining.update!(position: position) unless remaining.position == position
      end
    end
    broadcast_tier_list_update

    render json: { status: "ok", element_id: element.id }
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Тирлист не найден" }, status: :not_found
  end

  # POST /tier_lists/:tier_list_id/elements/import
  # Импортирует элементы выбранного каталога в тирлист как новые отдельные элементы.
  def import
    @tier_list = current_user.tier_lists.find(params[:tier_list_id])
    @catalog = current_user.catalogs.find(params[:catalog_id])

    imported_elements = []
    skipped_count = 0
    next_position = next_unranked_position
    imported_titles = []

    ActiveRecord::Base.transaction do
      @catalog.elements.each do |source_element|
        normalized_title = Element.normalize_title(source_element.title)

        # Используем ту же нормализацию, что и в валидации Element.
        if imported_titles.include?(normalized_title) || @tier_list.element_title_taken?(source_element.title)
          skipped_count += 1
          next
        end

        element = Element.create!(title: source_element.title, tier_list: @tier_list)
        @tier_list.tier_list_elements.create!(
          element: element,
          rank: TierList::UNRANKED,
          position: next_position
        )
        imported_elements << element
        imported_titles << normalized_title
        next_position += 1
      end
    end
    broadcast_tier_list_update

    respond_to do |format|
      format.turbo_stream do
        unranked_count = @tier_list.tier_list_elements.unranked.count
        render turbo_stream: [
          *imported_elements.map { |element| turbo_stream.append("tier-unranked-zone", partial: "tier_lists/card", locals: { element: element, show_delete: true }) },
          turbo_stream.update("tier-unranked-count", unranked_count.to_s),
          turbo_stream.update("tier-save-status", import_result_message(imported_elements.size, skipped_count))
        ]
      end
    end
  rescue ActiveRecord::RecordNotFound
    render json: { error: "Тирлист или каталог не найден" }, status: :not_found
  end

  private

  def element_params
    params.require(:element).permit(:title, :image)
  end

  def next_unranked_position
    last_position = @tier_list.tier_list_elements.unranked.maximum(:position)
    last_position ? last_position + 1 : 0
  end

  def import_result_message(imported_count, skipped_count)
    if imported_count.zero? && skipped_count.positive?
      "Новых элементов для импорта нет. Все элементы уже присутствуют в тирлисте."
    elsif skipped_count.positive?
      "Импортировано: #{imported_count} элементов. Пропущено: #{skipped_count} — такие названия уже есть в тирлисте."
    else
      "Импортировано: #{imported_count} элементов."
    end
  end

  def broadcast_tier_list_update
    @tier_list.broadcast_replace_to(
      @tier_list,
      target: "tier-content",
      partial: "tier_lists/board",
      locals: { tier_list: @tier_list }
    )
  end
end
