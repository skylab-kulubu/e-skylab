# Rol, yetki, sahiplik ve şema düzenini değiştiren her deyim, satırı ve adıyla kırmızı. DO gövdesi, oradaki EXECUTE dizeleri ve
# yorumla gizlenmiş deyim de görülür. Yorumda, dizede, CREATE FUNCTION gövdesinde duran sözcük ve "role" sütunu sayılmaz.
def y: [.lint.ihlaller[] | select(.kural == "yetki-degisikligi") | "\(.satir) \(.mesaj | split(":")[0])"];
.sonuc == "kaldi"
and [.goc_listesi[] | y] == [
  ["2 GRANT"], ["2 REVOKE"], ["2 ALTER DEFAULT PRIVILEGES"], ["3 OWNER TO"], ["2 REASSIGN/DROP OWNED"],
  ["2 CREATE/ALTER/DROP SCHEMA"], ["2 CREATE EXTENSION"], ["2 CREATE/ALTER/DROP ROLE"], ["2 SET ROLE", "3 SET ROLE"],
  ["2 SET SESSION AUTHORIZATION"], ["2 SECURITY DEFINER"], ["2 ROW LEVEL SECURITY"],
  ["5 GRANT", "6 REVOKE", "7 OWNER TO"], ["2 GRANT", "4 REVOKE"], [],
  ["2 ROW LEVEL SECURITY", "3 CREATE/ALTER/DROP POLICY"], ["2 CREATE/ALTER/DROP SCHEMA", "3 SET SCHEMA"], ["3 SET_CONFIG ROLE"],
  ["4 GRANT", "5 REVOKE", "6 SET_CONFIG ROLE"]]
and all(.goc_listesi[0:14] + .goc_listesi[15:] | .[]; .lint.sonuc == "kaldi")
