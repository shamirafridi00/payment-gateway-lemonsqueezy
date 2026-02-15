# Clear existing data
puts "🧹 Cleaning database..."
Comment.destroy_all
Post.destroy_all
User.destroy_all

puts "👥 Creating users..."

# Create users with different roles
free_user = User.create!(
  email: 'free@example.com',
  password: 'password123',
  password_confirmation: 'password123',
  role: 'free'
)
puts "✅ Free user created: #{free_user.email}"

pro_user = User.create!(
  email: 'pro@example.com',
  password: 'password123',
  password_confirmation: 'password123',
  role: 'pro'
)
puts "✅ Pro user created: #{pro_user.email}"

ultra_user = User.create!(
  email: 'ultra@example.com',
  password: 'password123',
  password_confirmation: 'password123',
  role: 'ultra'
)
puts "✅ Ultra user created: #{ultra_user.email}"

# Admin/test user
admin_user = User.create!(
  email: 'admin@example.com',
  password: 'password123',
  password_confirmation: 'password123',
  role: 'ultra'
)
puts "✅ Admin user created: #{admin_user.email}"

puts "\n📝 Creating blog posts..."

# Sample posts
posts_data = [
  {
    title: "Getting Started with Ruby on Rails",
    content: "Ruby on Rails is a powerful web application framework written in Ruby. It follows the Model-View-Controller (MVC) pattern and emphasizes convention over configuration.

Rails makes it easy to build web applications quickly. With its built-in tools and generators, you can scaffold entire resources in seconds. The framework includes everything you need to create database-backed web applications.

Some key features of Rails include:
- ActiveRecord for database interactions
- ActionView for templating
- ActionController for handling requests
- Built-in testing framework
- Asset pipeline for managing CSS and JavaScript

Whether you're building a simple blog or a complex e-commerce platform, Rails provides the tools you need to succeed.",
    user: pro_user
  },
  {
    title: "10 Tips for Better Code Quality",
    content: "Writing clean, maintainable code is essential for any developer. Here are ten practical tips to improve your code quality:

1. Write meaningful variable and function names
2. Keep functions small and focused
3. Follow the DRY principle (Don't Repeat Yourself)
4. Write tests for your code
5. Use version control effectively
6. Comment your code when necessary
7. Refactor regularly
8. Handle errors gracefully
9. Follow style guides and conventions
10. Review your own code before submitting

Remember, code is read more often than it's written. Taking time to write clean code pays dividends in the long run.",
    user: pro_user
  },
  {
    title: "Understanding RESTful APIs",
    content: "REST (Representational State Transfer) is an architectural style for designing networked applications. RESTful APIs use HTTP methods to perform operations on resources.

The main HTTP methods used in REST are:
- GET: Retrieve data
- POST: Create new resources
- PUT/PATCH: Update existing resources
- DELETE: Remove resources

A well-designed RESTful API is intuitive, consistent, and follows standard conventions. URLs should represent resources, and HTTP status codes should accurately reflect the result of operations.

For example:
GET /api/posts - Get all posts
GET /api/posts/1 - Get a specific post
POST /api/posts - Create a new post
PUT /api/posts/1 - Update a post
DELETE /api/posts/1 - Delete a post

Following REST principles makes your API easier to understand and use.",
    user: ultra_user
  },
  {
    title: "Introduction to Test-Driven Development",
    content: "Test-Driven Development (TDD) is a software development approach where tests are written before the actual code. The TDD cycle follows three steps: Red, Green, Refactor.

Red: Write a failing test that defines the desired functionality.
Green: Write the minimum code necessary to make the test pass.
Refactor: Improve the code while keeping tests passing.

Benefits of TDD include:
- Better code design
- Fewer bugs
- Living documentation
- Confidence in refactoring
- Faster debugging

TDD might feel slow at first, but it leads to more robust and maintainable code in the long run. The tests serve as both documentation and a safety net for future changes.",
    user: ultra_user
  },
  {
    title: "Database Optimization Techniques",
    content: "Database performance is crucial for web application success. Here are key optimization techniques:

Indexing: Add indexes to columns frequently used in WHERE clauses and JOIN operations. However, too many indexes can slow down write operations.

Query Optimization: Use EXPLAIN to analyze query performance. Avoid SELECT *, use specific columns instead. Limit results when possible.

Caching: Implement caching strategies to reduce database load. Use Redis or Memcached for frequently accessed data.

Connection Pooling: Reuse database connections instead of creating new ones for each request.

Normalization vs Denormalization: Find the right balance. Normalize to reduce redundancy, denormalize for read-heavy workloads.

Regular monitoring and profiling help identify bottlenecks before they become critical issues.",
    user: pro_user
  },
  {
    title: "The Importance of Code Reviews",
    content: "Code reviews are one of the most valuable practices in software development. They improve code quality, share knowledge, and catch bugs early.

Benefits of code reviews:
- Catch bugs and security issues
- Ensure code style consistency
- Share knowledge across the team
- Mentor junior developers
- Improve overall code quality

Best practices:
- Review small chunks of code
- Be constructive and respectful
- Focus on the code, not the person
- Automate what you can
- Don't just look for bugs

A good code review culture creates better developers and better code. Make it a priority in your team.",
    user: ultra_user
  },
  {
    title: "Microservices Architecture Explained",
    content: "Microservices architecture breaks down applications into small, independent services that communicate over networks. Each service focuses on a specific business capability.

Advantages:
- Independent deployment
- Technology diversity
- Fault isolation
- Scalability
- Team autonomy

Challenges:
- Distributed system complexity
- Data consistency
- Testing complexity
- Network latency
- Monitoring and debugging

Microservices aren't always the answer. They work best for large, complex applications with multiple teams. For smaller projects, a monolithic architecture might be more appropriate.

Consider your team size, application complexity, and operational maturity before adopting microservices.",
    user: pro_user
  },
  {
    title: "Security Best Practices for Web Developers",
    content: "Security should be a top priority in web development. Here are essential practices to protect your applications:

1. Input Validation: Never trust user input. Validate and sanitize all data.

2. Authentication & Authorization: Use strong password policies, implement 2FA, and follow the principle of least privilege.

3. HTTPS Everywhere: Always use HTTPS to encrypt data in transit.

4. SQL Injection Prevention: Use parameterized queries or ORMs.

5. XSS Protection: Escape output and use Content Security Policy headers.

6. CSRF Protection: Implement CSRF tokens for state-changing operations.

7. Dependency Management: Keep dependencies updated and audit for vulnerabilities.

8. Error Handling: Don't expose sensitive information in error messages.

9. Rate Limiting: Protect against brute force and DDoS attacks.

10. Regular Security Audits: Test your application regularly for vulnerabilities.

Security is not a one-time task but an ongoing process.",
    user: ultra_user
  },
  {
    title: "Modern JavaScript Features You Should Know",
    content: "JavaScript has evolved significantly in recent years. Here are modern features that every developer should know:

Arrow Functions: Concise syntax for writing functions.
const add = (a, b) => a + b;

Destructuring: Extract values from arrays and objects easily.
const { name, age } = user;

Template Literals: String interpolation and multi-line strings.
const message = `Hello, ${name}!`;

Promises & Async/Await: Handle asynchronous operations elegantly.
async function fetchData() {
  const response = await fetch(url);
  return response.json();
}

Spread Operator: Expand arrays and objects.
const newArray = [...oldArray, newItem];

Optional Chaining: Safely access nested properties.
const street = user?.address?.street;

These features make JavaScript code more readable and maintainable. Embrace modern JavaScript to write better code.",
    user: pro_user
  },
  {
    title: "Building Scalable Web Applications",
    content: "Scalability is crucial for growing applications. Here's how to build systems that scale:

Horizontal Scaling: Add more servers instead of making existing ones more powerful. Use load balancers to distribute traffic.

Caching Strategy: Implement multi-layer caching (browser, CDN, application, database). Cache expensive operations and frequently accessed data.

Database Scaling: Use read replicas, sharding, and proper indexing. Consider NoSQL for specific use cases.

Asynchronous Processing: Move time-consuming tasks to background jobs. Use message queues like RabbitMQ or AWS SQS.

CDN Usage: Serve static assets from CDNs to reduce server load and improve performance globally.

Monitoring & Metrics: Implement comprehensive logging and monitoring. Track key metrics like response time, error rate, and throughput.

Performance Testing: Load test your application regularly to identify bottlenecks before they affect users.

Planning for scale from the beginning is easier than retrofitting later.",
    user: ultra_user
  }
]

posts_data.each do |post_data|
  post = Post.create!(post_data)
  puts "✅ Created post: #{post.title}"
end

puts "\n💬 Creating comments..."

# Add comments to some posts (only ultra users can comment)
Post.limit(5).each do |post|
  rand(2..4).times do |i|
    comment = post.comments.create!(
      content: [
        "Great article! Very informative and well-written.",
        "Thanks for sharing this. I learned a lot from this post.",
        "Interesting perspective. I have a different approach but this is valuable.",
        "This helped me solve a problem I was facing. Much appreciated!",
        "Could you elaborate more on this topic in a future post?",
        "Excellent explanation. Looking forward to more content like this.",
        "I've been looking for information on this topic. Perfect timing!",
        "Well researched and presented. Keep up the good work!",
        "This is exactly what I needed to understand this concept better.",
        "Bookmarked for future reference. Great resource!"
      ].sample,
      user: ultra_user
    )
    puts "✅ Created comment on: #{post.title}"
  end
end

puts "\n" + "="*50
puts "🎉 Seed data created successfully!"
puts "="*50
puts "\n📊 Summary:"
puts "Users: #{User.count}"
puts "  - Free: #{User.where(role: 'free').count}"
puts "  - Pro: #{User.where(role: 'pro').count}"
puts "  - Ultra: #{User.where(role: 'ultra').count}"
puts "Posts: #{Post.count}"
puts "Comments: #{Comment.count}"
puts "\n🔑 Login Credentials:"
puts "Free User  - Email: free@example.com    | Password: password123"
puts "Pro User   - Email: pro@example.com     | Password: password123"
puts "Ultra User - Email: ultra@example.com   | Password: password123"
puts "Admin User - Email: admin@example.com   | Password: password123"
puts "="*50
