{
  activeContainers,
  containerArches,
  firstDrv,
}:
map (
  container:
  let
    arches = containerArches container;
    drv = firstDrv container;
    inherit (drv)
      category
      docPath
      features
      imageTag
      imageUser
      readOnlyRoot
      recipePath
      runAsNonRoot
      sourceDir
      variantKey
      ;
  in
  {
    name = container;
    parent = if variantKey != null then sourceDir else null;
    version = imageTag;
    user = imageUser;
    inherit
      category
      docPath
      features
      readOnlyRoot
      recipePath
      runAsNonRoot
      sourceDir
      ;
    description = drv.meta.description or "";
    platforms = map (a: a.platform) arches;
  }
) activeContainers
