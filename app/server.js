const express = require('express');
const { createClient } = require('redis');
const os = require('os');

const app = express();
const PORT = 3000;
const REDIS_URL = process.env.REDIS_URL || 'redis://redis:6379';
const CACHE_TTL_SECONDS = 60;

const redisClient = createClient({ url: REDIS_URL });
redisClient.on('error', (err) => console.error('Redis Client Error', err));

// Simulates an expensive DB query + CPU-intensive work (triggers auto-scaling on cache misses/traffic)
function expensiveOperation(id) {
  const start = Date.now();
  // Burn CPU for ~250ms so Docker stats detects CPU load during traffic spikes
  let hash = 0;
  while (Date.now() - start < 250) {
    hash = (hash + Math.sqrt(Math.random() * 10000)) % 100000;
  }
  return {
    id,
    result: Math.round(hash),
    computedAt: new Date().toISOString(),
    servedByContainer: os.hostname()
  };
}

app.get('/health', (req, res) => res.status(200).send('OK'));

app.get('/api/data/:id', async (req, res) => {
  const { id } = req.params;
  const cacheKey = `item:${id}`;

  try {
    // 1. Check external Redis cache
    const cachedData = await redisClient.get(cacheKey);

    if (cachedData) {
      // Cache HIT
      res.set('X-Cache', 'HIT');
      res.set('X-Served-By', os.hostname());
      return res.json(JSON.parse(cachedData));
    }

    // 2. Cache MISS: Execute expensive operation
    const freshData = expensiveOperation(id);

    // 3. Store in Redis with mandatory TTL (prevents stale data & memory leaks)
    await redisClient.set(cacheKey, JSON.stringify(freshData), {
      EX: CACHE_TTL_SECONDS
    });

    res.set('X-Cache', 'MISS');
    res.set('X-Served-By', os.hostname());
    return res.json(freshData);
  } catch (err) {
    console.error('Request error:', err);
    res.status(500).json({ error: 'Internal Server Error' });
  }
});

(async () => {
  await redisClient.connect();
  app.listen(PORT, () => {
    console.log(`API replica ${os.hostname()} listening on port ${PORT}`);
  });
})();