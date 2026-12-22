package in.servia.app.catalog.service.controller;

import in.servia.app.catalog.category.entity.ServiceCategoryEntity;
import in.servia.app.catalog.service.entity.PricingRuleEntity;
import in.servia.app.catalog.service.entity.ServiceAreaEntity;
import in.servia.app.catalog.service.service.CatalogService;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api")
public class CatalogController {

    private final CatalogService catalogService;

    public CatalogController(CatalogService catalogService) {
        this.catalogService = catalogService;
    }

    @GetMapping("/categories")
    public List<ServiceCategoryEntity> categories() {
        return catalogService.listCategories(false);
    }

    @GetMapping("/services")
    public List<Map<String, Object>> services(
            @RequestParam(required = false) String categoryId,
            @RequestParam(required = false) String query,
            @RequestParam(required = false) String city,
            @RequestParam(required = false) Boolean popular,
            @RequestParam(required = false) Boolean recommended) {
        return catalogService.searchServices(categoryId, query, city, popular, recommended, false);
    }

    @GetMapping("/services/{id}")
    public Map<String, Object> serviceDetail(
            @PathVariable String id,
            @RequestParam(required = false) String city) {
        return catalogService.serviceDetails(id, city);
    }

    @GetMapping("/areas")
    public List<ServiceAreaEntity> areas(@RequestParam(required = false) String city) {
        return catalogService.listAreas(city);
    }

    @GetMapping("/areas/cities")
    public List<String> cities() {
        return catalogService.listCities();
    }

    @GetMapping("/catalog/pricing-rules")
    public List<PricingRuleEntity> pricingRules() {
        return catalogService.activePricingRules();
    }
}
