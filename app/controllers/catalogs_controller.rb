class CatalogsController < ApplicationController
  before_action :require_login

  def show
    @catalog = current_user.catalogs.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    redirect_to root_path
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
end
