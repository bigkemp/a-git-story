const aedes = require('aedes')(); const { WebSocketServer, createWebSocketStream } = require('ws');
const wss = new WebSocketServer({ port: 9001, host: '127.0.0.1', handleProtocols: p => 'mqtt' });
wss.on('connection', ws => aedes.handle(createWebSocketStream(ws)));
console.log('mqtt ws on 9001');
