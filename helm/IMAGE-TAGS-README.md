# Image Tags Management

This directory contains configuration for managing Docker image tags for the OnlineStore application.

## Files

- `image-tags.yaml` - **SINGLE SOURCE OF TRUTH** for all service image versions
- `values.yaml` - Main Helm values file (service tags set to null, uses imageTags section)

## ✅ True Single Source of Truth Setup

The setup has been configured so that:
- All service `tag` values in `values.yaml` are set to `null`
- Templates automatically use values from the `imageTags` section
- **The `image-tags.yaml` file is REQUIRED** - no fallback values in `values.yaml`
- **Truly one place to manage all versions!**

## Important Notes

⚠️ **The `image-tags.yaml` file is mandatory** - Helm will fail with clear error messages if it's not provided.

✅ **This ensures everyone always uses the centralized version management.**

## How to Update Image Versions

### Method 1: Update image-tags.yaml file (Recommended)

Simply edit the `image-tags.yaml` file and run helm upgrade:

```yaml
imageTags:
  authService: "latest"
  productService: "latest"
  # ... other services
```

```bash
helm upgrade onlinestore . --namespace onlinestore --set image.registry=ghcr.io/store-engine -f image-tags.yaml
```

### Method 2: Override during Helm installation

You can override specific versions during Helm install/upgrade:

```bash
# Override single service
helm upgrade onlinestore . --namespace onlinestore --set image.registry=ghcr.io/store-engine --set imageTags.authService=latest

# Override multiple services
helm upgrade onlinestore . --namespace onlinestore --set image.registry=ghcr.io/store-engine \
  --set imageTags.authService=latest \
  --set imageTags.productService=latest
```

### Method 3: Use with custom values files

For different environments, you can create separate image tag files:

```bash
# Development
helm upgrade onlinestore . -f values.yaml -f image-tags-dev.yaml

# Staging  
helm upgrade onlinestore . -f values.yaml -f image-tags-staging.yaml

# Production
helm upgrade onlinestore . -f values.yaml -f image-tags-prod.yaml
```

## Service Image Tags

Current versions defined in `image-tags.yaml`:

- **authService**: latest
- **productService**: latest
- **managerService**: latest
- **orderService**: latest
- **gatewayService**: latest
- **uiService**: latest
- **kafdrop**: latest

## Benefits

1. **Centralized Version Management**: All image versions in one place
2. **Easy Updates**: Change versions without navigating large values.yaml
3. **Environment-Specific Versions**: Different tag files for different environments
4. **Rollback Capability**: Easy to revert to previous versions
5. **CI/CD Integration**: Scripts can easily update image-tags.yaml

## Example Usage

```bash
# Deploy with default versions
helm install onlinestore .

# Deploy with custom versions
helm install onlinestore . -f image-tags.yaml

# Upgrade specific service
helm upgrade onlinestore . --set imageTags.productService=1.2.0
```
