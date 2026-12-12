const http = require('http');

const MODE = process.argv[2] || 'spike'; // 'cache' or 'spike'
const DURATION_SEC = parseInt(process.argv[3] || '45', 10);
const CONCURRENCY = parseInt(process.argv[4] || '25', 10);

let completed = 0;
let hits = 0;
let misses = 0;
let totalLatency = 0;
const containers = new Set();
const endTime = Date.now() + DURATION_SEC * 1000;

function sendRequest() {
  if (Date.now() > endTime) return;

  // 'cache' mode hits IDs 1-5 repeatedly (high hit rate)
  // 'spike' mode hits random IDs 1-100000 (forces cache misses & CPU load to trigger autoscaling)
  const id = MODE === 'cache'
    ? Math.floor(Math.random() * 5) + 1
    : Math.floor(Math.random() * 100000) + 1;

  const start = Date.now();
  http.get(`http://localhost:8080/api/data/${id}`, (res) => {
    const cacheStatus = res.headers['x-cache'];
    const servedBy = res.headers['x-served-by'];
    if (cacheStatus === 'HIT') hits++;
    if (cacheStatus === 'MISS') misses++;
    if (servedBy) containers.add(servedBy);

    res.resume(); // Drain response body
    res.on('end', () => {
      totalLatency += Date.now() - start;
      completed++;
      sendRequest();
    });
  }).on('error', () => {
    sendRequest();
  });
}

console.log(`Running [${MODE.toUpperCase()}] load test for ${DURATION_SEC}s with ${CONCURRENCY} concurrent workers...`);
for (let i = 0; i < CONCURRENCY; i++) sendRequest();

setTimeout(() => {
  console.log('\n--- Load Test Results ---');
  console.log(`Total Requests:  ${completed}`);
  console.log(`Cache HITS:      ${hits}`);
  console.log(`Cache MISSES:    ${misses}`);
  console.log(`Avg Latency:     ${(totalLatency / (completed || 1)).toFixed(2)} ms`);
  console.log(`Unique Replicas: ${containers.size} (${[...containers].join(', ')})`);
  process.exit(0);
}, DURATION_SEC * 1000 + 500);