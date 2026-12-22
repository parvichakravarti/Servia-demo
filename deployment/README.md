# Deployment layout

Vercel can host the Flutter Web build as static assets (configure the Flutter build output directory and SPA rewrites as required). A conventional Spring Boot server should run on a Java-compatible application host, not as a standard Vercel static frontend deployment. PostgreSQL should use a managed database service with backups and network restrictions.
