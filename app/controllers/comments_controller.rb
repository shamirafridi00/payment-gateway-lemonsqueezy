class CommentsController < ApplicationController
  before_action :authenticate_user!
  before_action :check_comment_permission

  def create
    @post = Post.find(params[:post_id])
    @comment = @post.comments.build(comment_params)
    @comment.user = current_user

    if @comment.save
      redirect_to @post, notice: "Comment added successfully"
    else
      redirect_to @post, alert: "Error adding comment"
    end
  end

  def destroy
    @comment = Comment.find(params[:id])
    @post = @comment.post

    if current_user.can_manage_posts?
      @comment.destroy
      redirect_to @post, notice: "Comment deleted"
    else
      redirect_to @post, alert: "Permission denied"
    end
  end

  private

  def comment_params
    params.require(:comment).permit(:content)
  end

  def check_comment_permission
    unless current_user.can_comment?
      redirect_to posts_path, alert: "Upgrade to Ultra to comment"
    end
  end
end
