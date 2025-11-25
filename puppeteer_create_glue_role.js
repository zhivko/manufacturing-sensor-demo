// This script automates IAM role creation for AWS Glue using Puppeteer.
// Ensure Puppeteer is installed: npm install puppeteer
// Usage: node puppeteer_create_glue_role.js

const puppeteer = require('puppeteer');
const imaps = require('imap-simple');
require('dotenv').config();

async function getVerificationCode() {
  const config = {
    imap: {
      user: process.env.MAIL_USERNAME,
      password: process.env.MAIL_PASSWORD,
      host: 'imap.gmail.com',
      port: 993,
      tls: true,
      tlsOptions: { rejectUnauthorized: false },
      authTimeout: 3000
    }
  };

  const connection = await imaps.connect(config);
  await connection.openBox('INBOX');
  const searchCriteria = ['UNSEEN', ['FROM', 'no-reply@verify.signin.aws']];
  const fetchOptions = { bodies: ['HEADER', 'TEXT'], markSeen: false };
  const messages = await connection.search(searchCriteria, fetchOptions);

  if (messages.length === 0) {
    throw new Error('No verification email found');
  }

  // Sort messages by date descending to get the latest
  messages.sort((a, b) => new Date(b.attributes.date) - new Date(a.attributes.date));
  const latestMessage = messages[0];
  const body = latestMessage.parts.find(part => part.which === 'TEXT').body;
  const codeMatch = body.match(/\b\d{6}\b/);

  if (!codeMatch) {
    throw new Error('No code found in email');
  }

  connection.end();
  return codeMatch[0];
}

(async () => {
  const email = process.env.AWS_CONSOLE_EMAIL;
  const password = process.env.AWS_CONSOLE_PASSWORD;

  if (!email || !password) {
    console.error('AWS_CONSOLE_EMAIL or AWS_CONSOLE_PASSWORD is missing in the .env file.');
    process.exit(1);
  }

  console.log('Attempting to log in...');
  const browser = await puppeteer.launch({
    headless: false,
    defaultViewport: null,
    args: ['--start-maximized']
  });
  const page = await browser.newPage();

  try {
    // Navigate to AWS Console home page
    console.log('Navigating to AWS Console...');
    await page.goto('https://console.aws.amazon.com/console/home', {
      waitUntil: 'networkidle2',
      timeout: 30000
    });

    // Wait for and click "Signin using root user email" button
    console.log('Clicking "Signin using root user email"...');
    await page.waitForSelector('#root_account_signin', { timeout: 10000 });
    await page.click('#root_account_signin');

    // Wait for and fill email
    console.log('Entering email...');
    await page.waitForSelector('#resolving_input', { timeout: 10000 });
    await page.type('#resolving_input', email, { delay: 50 });
    await page.keyboard.press('Enter');

    // Wait for password field to appear
    console.log('Waiting for password field...');
    await page.waitForSelector('#password', { timeout: 10000 });

    // Wait for password field and fill it
    console.log('Entering password...');
    await page.waitForSelector('#password', { timeout: 10000 });
    await page.type('#password', password, { delay: 50 });
    await page.click('#signin_button');

    // Wait for verification code page
    console.log('Waiting for verification code page...');
    await page.waitForSelector('input[placeholder*="code"]', { timeout: 30000 });

    // Wait for email to arrive
    console.log('Waiting 3 seconds for email to arrive...');
    await new Promise(resolve => setTimeout(resolve, 3000));

    // Get the verification code from email
    console.log('Fetching verification code from email...');
    const code = await getVerificationCode();
    console.log('Entering verification code...');
    await page.type('input[placeholder*="code"]', code, { delay: 50 });
    await page.keyboard.press('Enter');

    // Wait for navigation to console
    console.log('Waiting for login to complete...');
    await page.waitForNavigation({ waitUntil: 'networkidle2', timeout: 30000 });

    // Navigate to IAM roles page
    console.log('Navigating to IAM Roles...');
    await page.goto('https://console.aws.amazon.com/iamv2/home#/roles', {
      waitUntil: 'networkidle2',
      timeout: 30000
    });

    // Wait for and click Create Role button
    console.log('Clicking Create Role...');
    await page.waitForSelector('button[data-testid="create-role-btn"]', { timeout: 10000 });
    await page.click('button[data-testid="create-role-btn"]');

    // Click Next to proceed to trusted entity selection
    console.log('Clicking Next...');
    await page.evaluate(() => {
      const xpathResult = document.evaluate('//button[span[text()="Next"]]', document, null, XPathResult.FIRST_ORDERED_NODE_TYPE, null);
      const button = xpathResult.singleNodeValue;
      if (button) button.click();
    });

    // Select AWS Service
    console.log('Selecting AWS Service...');
    await page.evaluate(() => {
      const selects = Array.from(document.querySelectorAll('select'));
      selects.forEach(select => {
        const options = Array.from(select.options).map(option => option.text);
        console.log('Select options:', options);
      });
      // Also log elements with role option
      const options = Array.from(document.querySelectorAll('[role="option"]'));
      const optionTexts = options.map(opt => opt.textContent.trim());
      console.log('Role options:', optionTexts);
    });

    // Search for Glue service
    console.log('Selecting Glue Service...');
    await page.waitForSelector('div[data-testid="common-use-case-select"] button', { timeout: 10000 });
    await page.click('div[data-testid="common-use-case-select"] button');
    await page.type('div[data-testid="common-use-case-select"] input', 'Glue', { delay: 50 });
    await page.keyboard.press('Enter');

    // Click Next
    await page.click('button:contains("Next")');

    // Attach AWSGlueServiceRole policy
    console.log('Attaching Policies...');
    await page.waitForSelector('input[placeholder="Search policies"]', { timeout: 10000 });
    await page.type('input[placeholder="Search policies"]', 'AWSGlueServiceRole', { delay: 50 });

    // Wait for policy to appear and select it
    await new Promise(resolve => setTimeout(resolve, 2000));
    await page.click('input[value="AWSGlueServiceRole"]');

    // Click Next
    await page.click('button:contains("Next")');

    // Enter role name and create
    console.log('Reviewing and Creating Role...');
    await page.waitForSelector('input[data-testid="input-role-name"]', { timeout: 10000 });
    await page.type('input[data-testid="input-role-name"]', 'AWSGlueServiceRole-ManufacturingSensorData', { delay: 50 });

    // Click Create Role
    await page.click('button[data-testid="create-role-button"]');

    // Wait for role creation to complete
    await page.waitForSelector('div[data-testid="alert-success"]', { timeout: 30000 });
    console.log('Role created successfully!');

  } catch (error) {
    console.error('Error during automation:', error);
    console.log('Current URL:', page.url());

    // Take screenshot for debugging
    await page.screenshot({ path: 'error_screenshot.png', fullPage: true });
    console.log('Screenshot saved as error_screenshot.png');
  } finally {
    // Keep browser open for inspection
    console.log('Script completed. Browser will remain open for inspection.');
    // Uncomment the line below to automatically close the browser
    // await browser.close();
  }
})();