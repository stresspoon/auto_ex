module Verifiers
  class Base
    def initialize(url)
      @url = url
    end

    def verify
      raise NotImplementedError
    end

    private

    def success(details)
      { passed: true, details: details }
    end

    def failure(details)
      { passed: false, details: details }
    end
  end
end 