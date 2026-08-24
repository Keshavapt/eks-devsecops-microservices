# ---------- Runtime only ----------
# Static site: nothing to compile, so no builder stage needed.
FROM nginx:1.27-alpine

# Static content into nginx's default docroot
COPY src/ /usr/share/nginx/html/

# Official nginx image auto-runs envsubst over /etc/nginx/templates/*.template
# and writes the result to /etc/nginx/conf.d/default.conf
COPY nginx.conf.template /etc/nginx/templates/default.conf.template

# Mirrors the ${SERVER_PORT:<default>} override convention of the backend services
ENV PORT=8085

EXPOSE 8085
