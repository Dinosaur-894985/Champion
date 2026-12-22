// Bound Duelist 전용 소개 서버 (PeerJS 서버, MIT). Render 무료 웹 서비스에서 돌린다.
// 게임은 wss://<주소>/peerjs?key=peerjs&id=…&token=… 로 붙는다. 첫 화면 "/" 는 깨우기·상태 확인용.
const { PeerServer } = require("peer");

const port = Number(process.env.PORT || 9000);
PeerServer({
  port,
  host: "0.0.0.0",
  path: "/",
  key: "peerjs",
  proxied: true,          // Render 앞단 프록시 뒤에 있다
  alive_timeout: 60000,
  expire_timeout: 5000,
  concurrent_limit: 5000,
});
console.log(`Bound Duelist signal server on port ${port}`);
