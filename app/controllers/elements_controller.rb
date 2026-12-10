class ElementsController < ApplicationController
  before_action :require_login

  def show
    @catalog = current_user.catalogs.or(Catalog.where(is_public: true)).find(params[:catalog_id])
    @element = @catalog.elements.find(params[:id])
    @can_manage_catalog = @catalog.user_id == current_user.id
  rescue ActiveRecord::RecordNotFound
    redirect_to root_path
  end

  def edit
    @catalog = current_user.catalogs.find(params[:catalog_id])
    @element = @catalog.elements.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end

  def update
    @catalog = current_user.catalogs.find(params[:catalog_id])
    @element = @catalog.elements.find(params[:id])

    permitted_params = element_params
    remove_image = permitted_params.delete(:remove_image) == "1"
    new_image_selected = permitted_params[:image].present?

    if @element.update(permitted_params)
      @element.image.purge if remove_image && !new_image_selected && @element.image.attached?
      broadcast_catalog_update
      redirect_to catalog_element_path(@catalog, @element)
    else
      @remove_image = remove_image
      render :edit, status: :unprocessable_entity
    end
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end

  def create
    @catalog = current_user.catalogs.find(params[:catalog_id])
    @element = @catalog.elements.new(element_params)

    if @element.save
      broadcast_catalog_update
      redirect_to catalog_path(@catalog)
    else
      redirect_to catalog_path(@catalog)
    end
  rescue ActiveRecord::RecordNotFound
    redirect_to root_path
  end

  # DELETE /catalogs/:catalog_id/elements/:id
  def destroy
    @catalog = current_user.catalogs.find(params[:catalog_id])
    @element = @catalog.elements.find(params[:id])
    @element.remove_from_catalog!
    broadcast_catalog_update

    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.remove("element_#{@element.id}") }
      format.html { redirect_to catalog_path(@catalog) }
    end
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end

  private

  def element_params
    params.require(:element).permit(:title, :description, :rating, :image, :remove_image)
  end

  def broadcast_catalog_update
    @catalog.broadcast_replace_to(
      @catalog,
      target: "catalog-elements-content",
      partial: "catalogs/elements_content",
      locals: { catalog: @catalog }
    )
  end
end
