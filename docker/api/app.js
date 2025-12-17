const express = require('express');
const { Pool} = require('pg')
 
const app = express();
const PORT = process.env.PORT || 3000;

// Database connection pool
const pool = new Pool({
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT || 5432),
  database: process.env.DB_NAME,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  ssl: process.env.DB_SSL === 'true'
    ? { rejectUnauthorized: false }
    : false,
});

// Test connection and create table
async function initDatabase() {
  const client = await pool.connect();

  try {
    console.log('Connecting to database...');

    await client.query('SELECT 1');

    await client.query(`
      CREATE TABLE IF NOT EXISTS items (
        id SERIAL PRIMARY KEY,
        title TEXT NOT NULL,
        description TEXT,
        status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'complete')),
        created_at TIMESTAMPTZ DEFAULT NOW()
      );
    `);

    console.log('Database initialized');
  } catch (err) {
    console.error('Database initialization failed:', err.message);
    throw err;
  } finally {
    client.release();
  }
}


// Middleware to parse JSON
app.use(express.json());

// Health check
app.get('/health', async (req, res) => {
  try {
    await pool.query('SELECT 1');
    res.status(200).json({ status: 'healthy', database: 'connected' });
  } catch (err) {
    res.status(503).json({ status: 'unhealthy', error: err.message });
  }
});

// Get all items
app.get('/api/items', async (req, res) => {
  // Query database
  try {
    const result = await pool.query('SELECT * FROM items ORDER by created_at DESC');
    res.json({success: true, data: result.rows});
  } catch (err) {
    console.error('Error fetching items:', err.message);
    res.status(500).json({success: false, error: err.message });
  }
});

// Initialize DB then start server
initDatabase()
  .then(() => {
    app.listen(PORT, () => {
      console.log(`API server running on port ${PORT}`);
    });
  })
  .catch(err => {
    console.error('Failed to start server:', err);
    process.exit(1);
  });
