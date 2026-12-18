# keeps a certificate that this machine signs for itself, in the directory it
# is run from: cert.pem and key.pem. makes one when there is none, and a new
# one shortly before the old one runs out
#
#   kudzu-certificate <hostname>
#
# 820 days, since apple refuses anything longer than 825

host=$1

if [ -s cert.pem ] && [ -s key.pem ] \
  && openssl x509 -in cert.pem -noout -checkend $((30 * 24 * 3600)) >/dev/null \
  && openssl x509 -in cert.pem -noout -checkhost "$host" | grep -q "does match"; then
  exit 0
fi

umask 077
openssl req -x509 -newkey ec -pkeyopt ec_paramgen_curve:prime256v1 -nodes \
  -days 820 -subj "/CN=$host" \
  -addext "subjectAltName=DNS:$host" \
  -addext "extendedKeyUsage=serverAuth" \
  -keyout key.pem.new -out cert.pem.new
mv key.pem.new key.pem
mv cert.pem.new cert.pem
echo "made a certificate for $host"
