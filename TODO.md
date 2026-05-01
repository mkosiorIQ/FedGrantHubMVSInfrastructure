# TODO

1. Fix git hub naming
    - mkosiorIQ/fedgranthub-infrastructure-terraform
    - mkosiorIQ/fedgranthub-application

2. Add support to load dev, test, prod
    Noting:
    Test's approach is more technically correct.

    The test stack is fully self-contained — it creates its own VPC, its own security groups, and its own everything. That means:

    It can be destroyed and recreated without touching anything else
    Test workloads are truly isolated from core infrastructure
    The stack is independently deployable and independently destroyable
    Dev takes shortcuts by borrowing the core network and security groups (../../../core/network, ../../../core/security-groups). That introduces coupling — you can't tear down core without breaking dev, and any change to core networking affects dev directly.

    The tradeoff is that dev was likely designed that way intentionally: dev sits close to the management cluster and needs tighter integration (e.g. ArgoCD on the management cluster managing workloads on dev). But from a pure infrastructure isolation standpoint, test is the cleaner model.

    If you were designing a third environment (e.g. staging), you'd want to follow the test pattern — own VPC, own security groups, no dependencies on core network resources.
