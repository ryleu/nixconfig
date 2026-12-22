# what a board says about itself, for the rest of a runner to read
{ lib, ... }:
{
  options.services.kudzu.board.wifi = lib.mkOption {
    type = lib.types.bool;
    default = false;
    description = "Whether the board has a wifi chip that works. Each board sets this for itself.";
  };
}
