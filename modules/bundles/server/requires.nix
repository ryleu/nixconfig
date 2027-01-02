# a server is reached over ssh, and puts its web services behind kudzu, which
# gives each one a name and lists them on a dashboard
{
  requires.server = [
    "sshd"
    "kudzu-trellis"
  ];
}
