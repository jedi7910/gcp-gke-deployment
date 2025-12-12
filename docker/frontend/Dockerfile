# Use Nginx Alpine as the base image
FROM nginx:alpine

# Copy custom nginx config
COPY nginx.conf /etc/nginx/nginx.conf

# Copy static frontend files
COPY index.html /usr/share/nginx/html/

# Expose port 80
EXPOSE 80
