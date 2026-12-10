class CatalogsController < ApplicationController
  before_action :require_login

  def show
    @catalog = accessible_catalogs.find(params[:id])
    @can_manage_catalog = @catalog.user_id == current_user.id
    @back_path = @can_manage_catalog ? root_path : user_path(@catalog.user_id)
  rescue ActiveRecord::RecordNotFound
    redirect_to root_path
  end

  def visibility
    @catalog = current_user.catalogs.find(params[:id])
    @catalog.update!(is_public: !@catalog.is_public)

    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.replace("catalog-visibility", partial: "catalogs/visibility_button", locals: { catalog: @catalog }) }
      format.html { redirect_to catalog_path(@catalog) }
    end
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end

  def create
    @catalog = current_user.catalogs.new(catalog_params)

    if @catalog.save
      redirect_to root_path
    else
      respond_to do |format|
        format.html { redirect_to root_path }
        format.turbo_stream { render :create_error }
      end
    end
  end

  def destroy
    @catalog = current_user.catalogs.find(params[:id])
    @catalog.destroy!

    respond_to do |format|
      format.turbo_stream { render turbo_stream: turbo_stream.remove("catalog_#{@catalog.id}") }
      format.html { redirect_to root_path }
    end
  rescue ActiveRecord::RecordNotFound
    head :not_found
  end

  private

  def catalog_params
    params.require(:catalog).permit(:name, :description, :border_color)
  end

  def accessible_catalogs
    current_user.catalogs.or(Catalog.where(is_public: true))
  end
end
