const express = require('express');

const app = express();
app.use(express.json());

const APP_VERSION = process.env.APP_VERSION || '1.0.0';
const APP_COLOR = process.env.APP_COLOR || 'blue';

app.get('/', (req, res) => {
  res.status(200).json({
    service: 'secure-devsecops-app',
    message: 'Application is running securely!',
    version: APP_VERSION,
    environment: APP_COLOR,
    timestamp: new Date().toISOString()
  });
});

app.get('/health', (req, res) => {
  res.status(200).json({
    status: 'UP',
    version: APP_VERSION,
    environment: APP_COLOR
  });
});

app.get('/api/status', (req, res) => {
  res.status(200).json({
    pipeline: 'DevSecOps CI/CD with Blue-Green Deployment',
    activeSlot: APP_COLOR,
    version: APP_VERSION
  });
});

module.exports = app;