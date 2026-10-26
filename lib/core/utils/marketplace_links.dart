Uri shopeeSearchUri(String keyword) {
  return Uri.https('shopee.co.id', '/search', {'keyword': keyword});
}

Uri tokopediaSearchUri(String keyword) {
  return Uri.https('www.tokopedia.com', '/search', {'q': keyword});
}
